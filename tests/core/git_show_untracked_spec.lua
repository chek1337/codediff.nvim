-- Test: get_status honors the show_untracked option
-- Validates that untracked files are included by default (-uall) and excluded
-- when show_untracked = false (-uno), which is the fast path for large repos.

local git = require("codediff.core.git")

-- Helper: create a temp git repo (uses table-form vim.fn.system for Windows compat)
local function create_repo()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  local function run(...)
    return vim.fn.system(vim.list_extend({ "git", "-C", dir }, { ... }))
  end
  run("init")
  run("config", "user.email", "test@test.com")
  run("config", "user.name", "test")
  return dir, run
end

-- Helper: synchronously fetch status with the given opts
local function get_status_sync(dir, opts)
  local done = false
  local result = nil
  git.get_status(dir, function(err, status_result)
    assert.is_nil(err)
    result = status_result
    done = true
  end, opts)
  vim.wait(5000, function() return done end)
  assert.is_true(done, "Callback should complete")
  return result
end

-- Helper: find a file by path across unstaged + staged groups
local function find(status, path)
  for _, group in ipairs({ status.unstaged, status.staged }) do
    for _, f in ipairs(group) do
      if f.path == path then
        return f
      end
    end
  end
  return nil
end

describe("get_status show_untracked option", function()
  it("includes untracked files by default", function()
    local dir, run = create_repo()
    vim.fn.writefile({ "content" }, dir .. "/tracked.lua")
    run("add", ".")
    run("commit", "-m", "initial")

    -- Modify tracked + add an untracked file
    vim.fn.writefile({ "changed" }, dir .. "/tracked.lua")
    vim.fn.writefile({ "new" }, dir .. "/untracked.lua")

    local status = get_status_sync(dir, nil)
    assert.is_not_nil(find(status, "tracked.lua"), "tracked file should appear")
    local untracked = find(status, "untracked.lua")
    assert.is_not_nil(untracked, "untracked file should appear by default")
    assert.equal("??", untracked.status)

    vim.fn.delete(dir, "rf")
  end)

  it("excludes untracked files when show_untracked = false", function()
    local dir, run = create_repo()
    vim.fn.writefile({ "content" }, dir .. "/tracked.lua")
    run("add", ".")
    run("commit", "-m", "initial")

    vim.fn.writefile({ "changed" }, dir .. "/tracked.lua")
    vim.fn.writefile({ "new" }, dir .. "/untracked.lua")

    local status = get_status_sync(dir, { show_untracked = false })
    assert.is_not_nil(find(status, "tracked.lua"), "tracked file should still appear")
    assert.is_nil(find(status, "untracked.lua"), "untracked file should be hidden")

    vim.fn.delete(dir, "rf")
  end)
end)
