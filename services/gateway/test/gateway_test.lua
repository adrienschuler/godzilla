local TOKEN = ("0123456789abcdef"):rep(4)

local session
local connect_err
local get_err
local forwarded

_G.ngx = {
    HTTP_UNAUTHORIZED = 401,
    HTTP_INTERNAL_SERVER_ERROR = 500,
    ERR = 4,
    null = {},
    var = {},
    req = {
        set_header = function(name, value)
            forwarded[name] = value
        end,
    },
    exit = function(status)
        return status
    end,
    log = function() end,
    re = {
        find = function(subject)
            return #subject == 64 and subject:match("^%x+$") and 1
        end,
    },
}

package.loaded["resty.redis"] = {
    new = function()
        return {
            set_timeout = function() end,
            set_keepalive = function() end,
            connect = function()
                return not connect_err, connect_err
            end,
            get = function(_, key)
                if get_err then
                    return nil, get_err
                end
                return key == "session:" .. TOKEN and session or ngx.null
            end,
        }
    end,
}

local gateway = dofile("gateway.lua")

describe("authenticate", function()
    before_each(function()
        session, connect_err, get_err, forwarded = "alice", nil, nil, {}
        ngx.var.cookie_auth_token = TOKEN
    end)

    it("forwards the user and token of a valid session", function()
        assert.is_nil(gateway.authenticate())
        assert.are.same({ ["X-Authenticated-User"] = "alice", ["X-Session-Token"] = TOKEN }, forwarded)
    end)

    it("rejects a missing cookie", function()
        ngx.var.cookie_auth_token = nil
        assert.are.equal(401, gateway.authenticate())
    end)

    it("rejects a malformed token", function()
        ngx.var.cookie_auth_token = "bad token!"
        assert.are.equal(401, gateway.authenticate())
    end)

    it("rejects an unknown session", function()
        session = nil
        assert.are.equal(401, gateway.authenticate())
    end)

    it("fails when redis is unreachable", function()
        connect_err = "connection refused"
        assert.are.equal(500, gateway.authenticate())
    end)

    it("fails when redis does not answer", function()
        get_err = "timeout"
        assert.are.equal(500, gateway.authenticate())
    end)
end)
