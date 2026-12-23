local redis = require("resty.redis")

local host = os.getenv("REDIS_HOST") or "127.0.0.1"

local _M = {}

local function fail(action, err)
    ngx.log(ngx.ERR, "redis ", action, " failed: ", err)
    return ngx.exit(ngx.HTTP_INTERNAL_SERVER_ERROR)
end

--- Resolve the session cookie to a username, forwarded upstream with the token.
function _M.authenticate()
    local token = ngx.var.cookie_auth_token
    if not token or not ngx.re.find(token, "^[0-9a-f]{64}$", "jo") then
        return ngx.exit(ngx.HTTP_UNAUTHORIZED)
    end

    local red = redis:new()
    red:set_timeout(1000)
    local ok, connect_err = red:connect(host, 6379)
    if not ok then
        return fail("connect", connect_err)
    end
    local username, get_err = red:get("session:" .. token)
    if not username then
        return fail("get", get_err)
    end
    red:set_keepalive(10000, 100)

    if username == ngx.null then
        return ngx.exit(ngx.HTTP_UNAUTHORIZED)
    end
    ngx.req.set_header("X-Authenticated-User", username)
    ngx.req.set_header("X-Session-Token", token)
end

return _M
