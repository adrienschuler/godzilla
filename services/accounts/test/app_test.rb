# frozen_string_literal: true

ENV["RACK_ENV"] = "test"

require "json"
require "minitest/autorun"
require "mock_redis"
require "rack/test"

class FakeCollection
  def initialize
    @docs = {}
  end

  def insert_one(doc)
    raise Mongo::Error::OperationFailure.new("duplicate key error", nil, code: 11_000) if @docs.key?(doc[:username])

    @docs[doc[:username]] = doc.transform_keys(&:to_s)
  end

  def find(query)
    [@docs[query[:username]]].compact
  end
end

class FakeMongo
  def initialize
    @users = FakeCollection.new
  end

  def [](_name) = @users
  def database = self
  def command(**) = [{ "ok" => 1 }]
end

require_relative "../app"

class AppTest < Minitest::Test
  include Rack::Test::Methods

  def app
    Sinatra::Application
  end

  def setup
    @redis = MockRedis.new
    app.set :mongo, FakeMongo.new
    app.set :redis, @redis
  end

  def json_response
    JSON.parse(last_response.body)
  end

  def post_json(path, body)
    post path, body.to_json, "CONTENT_TYPE" => "application/json"
  end

  def test_healthz
    get "/healthz"
    assert_equal 200, last_response.status
    assert_equal "ok", json_response["status"]
  end

  def test_register_success
    post_json "/user/register", { username: "alice", password: "secret123" }
    assert_equal 201, last_response.status
    assert_equal "success", json_response["status"]
  end

  def test_register_duplicate
    post_json "/user/register", { username: "alice", password: "secret123" }
    assert_equal 201, last_response.status

    post_json "/user/register", { username: "alice", password: "other1234" }
    assert_equal 409, last_response.status
    assert_includes json_response["message"], "already exists"
  end

  def test_register_rejects_ambiguous_usernames
    ["alice ", "al\nice", "al ice", "../alice", "a" * 33].each do |username|
      post_json "/user/register", { username: username, password: "secret123" }
      assert_equal 400, last_response.status, username.inspect
    end
  end

  def test_register_rejects_password_length
    ["short", "a" * 73].each do |password|
      post_json "/user/register", { username: "alice", password: password }
      assert_equal 400, last_response.status, password
    end
  end

  def test_register_missing_fields
    post_json "/user/register", { username: "", password: "" }
    assert_equal 400, last_response.status
  end

  def test_register_no_body
    post_json "/user/register", {}
    assert_equal 400, last_response.status
  end

  def test_login_success
    post_json "/user/register", { username: "bob", password: "pass1234" }
    assert_equal 201, last_response.status

    post_json "/user/login", { username: "bob", password: "pass1234" }
    assert_equal 200, last_response.status
    assert_equal "success", json_response["status"]

    cookie = last_response.headers["set-cookie"]
    assert_includes cookie, "auth_token="
  end

  def test_login_wrong_password
    post_json "/user/register", { username: "bob", password: "pass1234" }
    post_json "/user/login", { username: "bob", password: "wrong" }
    assert_equal 401, last_response.status
  end

  def test_login_nonexistent_user
    post_json "/user/login", { username: "nobody", password: "pass" }
    assert_equal 401, last_response.status
  end

  def test_login_rejects_mongo_operators
    post_json "/user/register", { username: "bob", password: "pass1234" }
    post_json "/user/login", { username: { "$ne" => "" }, password: "pass1234" }
    assert_equal 400, last_response.status
  end

  def test_login_rejects_non_object_body
    post_json "/user/login", ["bob"]
    assert_equal 400, last_response.status
  end

  def test_cookie_is_secure_behind_https
    post_json "/user/register", { username: "bob", password: "pass1234" }
    header "X-Forwarded-Proto", "https"
    post_json "/user/login", { username: "bob", password: "pass1234" }
    assert_match(/; secure/i, last_response.headers["set-cookie"])
  end

  def test_rejects_text_bcrypt_and_mongo_cannot_store
    [
      '{"username":"alice","password":"secret\\u0000123"}',
      "{\"username\":\"alice\xFF\",\"password\":\"secret123\"}"
    ].each do |body|
      %w[/user/register /user/login].each do |path|
        post path, body, "CONTENT_TYPE" => "application/json"
        assert_equal 400, last_response.status, body.inspect
      end
    end
  end

  def test_login_missing_fields
    post_json "/user/login", { username: "", password: "" }
    assert_equal 400, last_response.status
  end

  def test_logout
    post "/user/logout"
    assert_equal 200, last_response.status
    assert_equal "success", json_response["status"]
  end

  def test_logout_clears_session
    post_json "/user/register", { username: "carol", password: "pass1234" }
    post_json "/user/login", { username: "carol", password: "pass1234" }

    cookie = last_response.headers["set-cookie"]
    token = cookie[/auth_token=([^;]+)/, 1]
    assert @redis.exists?("session:#{token}")

    published = []
    @redis.define_singleton_method(:publish) { |*message| published << message }
    set_cookie "auth_token=#{token}"
    post "/user/logout"
    assert_equal 200, last_response.status
    refute @redis.exists?("session:#{token}")
    assert_equal [["session:revoked", token]], published
  end
end
