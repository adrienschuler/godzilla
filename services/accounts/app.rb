# frozen_string_literal: true

require "bcrypt"
require "json"
require "logger"
require "mongo"
require "redis"
require "securerandom"
require "sinatra"

BCRYPT_COST = 12
COOKIE_NAME = "auth_token"
# bcrypt ignores what follows the 72nd byte.
PASSWORD_BYTES = 8..72
SESSION_TTL = 86_400
# Travels in an HTTP header, whose parsers trim whitespace: "alice " would pass for "alice".
USERNAME = /\A[a-zA-Z0-9_-]{1,32}\z/
# Checked when the user is unknown, so that both failures take the same time.
UNKNOWN_USER_HASH = BCrypt::Password.create(SecureRandom.hex, cost: BCRYPT_COST).to_s

configure do
  set :logger, Logger.new($stdout)
end

configure :development, :production do
  mongo = Mongo::Client.new(ENV.fetch("MONGO_URI", "mongodb://localhost:27017/godzilla"))
  mongo[:users].indexes.create_one({ username: 1 }, unique: true)
  set :mongo, mongo
  set :redis, Redis.new(url: ENV.fetch("REDIS_URL", "redis://localhost:6379"))
end

before do
  content_type :json
end

helpers do
  def reject(status_code, message)
    halt status_code, { status: "error", message: message }.to_json
  end

  def credentials
    body = JSON.parse(request.body.read)
    pair = body.values_at("username", "password") if body.is_a?(Hash)
    return pair if pair&.all? { |value| storable?(value) }

    reject 400, "Username and password are required"
  rescue JSON::ParserError
    reject 400, "Invalid JSON"
  end

  # bcrypt refuses NUL, and MongoDB invalid UTF-8.
  def storable?(value) = value.is_a?(String) && !value.empty? && value.valid_encoding? && !value.include?("\0")

  def session_key(token) = "session:#{token}"
end

get "/healthz" do
  settings.redis.ping
  settings.mongo.database.command(ping: 1)
  { status: "ok" }.to_json
rescue Redis::BaseError, Mongo::Error => e
  settings.logger.error("healthz failed: #{e.message}")
  reject 503, "Service unavailable"
end

post "/user/register" do
  username, password = credentials
  reject 400, "Username must be 1 to 32 letters, digits, - or _" unless USERNAME.match?(username)
  reject 400, "Password must be 8 to 72 bytes" unless PASSWORD_BYTES.cover?(password.bytesize)

  begin
    settings.mongo[:users].insert_one(
      username: username,
      password: BCrypt::Password.create(password, cost: BCRYPT_COST).to_s
    )
  rescue Mongo::Error::OperationFailure => e
    raise unless e.code == 11_000

    reject 409, "Username already exists"
  end

  settings.logger.info("user registered: #{username}")
  status 201
  { status: "success", message: "User registered successfully" }.to_json
end

post "/user/login" do
  username, password = credentials
  user = settings.mongo[:users].find(username: username).first
  hash = BCrypt::Password.new(user ? user["password"] : UNKNOWN_USER_HASH)
  reject 401, "Invalid credentials" unless hash == password

  token = SecureRandom.hex(32)
  settings.redis.setex(session_key(token), SESSION_TTL, username)
  response.set_cookie(
    COOKIE_NAME,
    value: token, max_age: SESSION_TTL, path: "/", httponly: true, same_site: :lax, secure: request.ssl?
  )
  { status: "success", message: "Logged in successfully" }.to_json
end

post "/user/logout" do
  token = request.cookies[COOKIE_NAME]
  if token
    settings.redis.del(session_key(token))
    settings.redis.publish("session:revoked", token)
  end
  response.delete_cookie(COOKIE_NAME, path: "/")
  { status: "success", message: "Logged out" }.to_json
end
