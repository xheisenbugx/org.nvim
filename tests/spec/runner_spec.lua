local root = vim.fs.normalize(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h:h"))

describe("test runner", function()
  it("fails a describe whose body errors, without leaking it into later files", function()
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir, "p")
    local a, b = dir .. "/a_spec.lua", dir .. "/b_spec.lua"
    vim.fn.writefile({
      'describe("outer", function()',
      "  before_each(function() error('leaked hook') end)",
      "  error('boom')",
      "end)",
    }, a)
    vim.fn.writefile({
      'describe("later", function()',
      '  it("runs alone", function() end)',
      "end)",
    }, b)
    local res = vim
      .system({ vim.v.progpath, "--headless", "-u", root .. "/tests/minimal_init.lua", "-l", root .. "/tests/run.lua", a, b })
      :wait()
    vim.fn.delete(dir, "rf")
    -- stdout is in text mode on Windows: \r\n
    res.stdout = res.stdout:gsub("\r\n", "\n")
    eq(1, res.code)
    ok(res.stdout:find("FAIL: outer\n    [^\n]*boom"), res.stdout)
    ok(res.stdout:find("1 passed, 1 failed", 1, true), res.stdout)
  end)

  it("runs perf_budgets_spec in parallel under coverage and still honors ORG_TEST_PERF=0", function()
    skip_on_windows("make coverage runs on Linux (the Coverage workflow)")
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir, "p")
    local perf = dir .. "/perf_budgets_spec.lua"
    local other = dir .. "/other_spec.lua"
    local counts = dir .. "/counts"
    vim.fn.writefile({ 'describe("perf", function() it("ok", function() end) end)' }, perf)
    vim.fn.writefile({
      "-- padding so other_spec is larger than perf_budgets_spec on disk: " .. string.rep("x", 200),
      'describe("other", function() it("ok", function() end) end)',
    }, other)

    local function run(env)
      local cmd = {
        vim.v.progpath,
        "--headless",
        "-u",
        root .. "/tests/minimal_init.lua",
        "-l",
        root .. "/tests/run.lua",
        perf,
        other,
      }
      local res = vim
        .system(cmd, {
          text = true,
          env = vim.tbl_extend("force", {
            ORG_TEST_WORKER = "",
            ORG_TEST_JOBS = "2",
            ORG_TEST_SHARD = "",
            ORG_TEST_PERF = "",
            ORG_TEST_PROGRESS = "1",
            ORG_TEST_RESULT = "",
            ORG_TEST_RERUN_QUARANTINED = "",
            ORG_COVERAGE_DIR = "",
            XDG_DATA_HOME = dir .. "/data",
          }, env),
        })
        :wait(60000)
      return res.code, (res.stdout or ""):gsub("\r\n", "\n"), (res.stderr or ""):gsub("\r\n", "\n")
    end

    -- without coverage: perf_budgets_spec is solo, so other_spec launches first
    local code1, out1, err1 = run({})
    eq(0, code1, out1 .. err1)
    ok(out1:find("2 passed, 0 failed", 1, true), out1)
    local p_other1 = err1:find("== other_spec.lua", 1, true)
    local p_perf1 = err1:find("== perf_budgets_spec.lua", 1, true)
    ok(p_other1 and p_perf1 and p_other1 < p_perf1, err1)

    -- under coverage: perf_budgets_spec is not solo and is weighted heaviest, so it launches first
    local code2, out2, err2 = run({ ORG_COVERAGE_DIR = counts })
    eq(0, code2, out2 .. err2)
    ok(out2:find("2 passed, 0 failed", 1, true), out2)
    local p_other2 = err2:find("== other_spec.lua", 1, true)
    local p_perf2 = err2:find("== perf_budgets_spec.lua", 1, true)
    ok(p_other2 and p_perf2 and p_perf2 < p_other2, err2)

    -- ORG_TEST_PERF=0 still excludes perf_budgets_spec under coverage
    local code3, out3, err3 = run({ ORG_COVERAGE_DIR = counts, ORG_TEST_PERF = "0" })
    eq(0, code3, out3 .. err3)
    ok(out3:find("1 passed, 0 failed", 1, true), out3)
    eq(nil, err3:find("== perf_budgets_spec.lua", 1, true), err3)

    vim.fn.delete(dir, "rf")
  end)

  it("spreads small emacs_faces_*_spec wrappers evenly across shards", function()
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir, "p")
    local files = {}
    for _, name in ipairs({ "a", "b", "c", "d" }) do
      local f = dir .. "/emacs_faces_" .. name .. "_spec.lua"
      vim.fn.writefile({ ('describe("f_%s", function() it("ok", function() end) end)'):format(name) }, f)
      files[#files + 1] = f
    end
    for i = 1, 4 do
      local f = dir .. "/other_" .. i .. "_spec.lua"
      vim.fn.writefile({
        "-- " .. string.rep("x", 2000),
        ('describe("o_%d", function() it("ok", function() end) end)'):format(i),
      }, f)
      files[#files + 1] = f
    end
    for s = 1, 4 do
      local cmd = {
        vim.v.progpath,
        "--headless",
        "-u",
        root .. "/tests/minimal_init.lua",
        "-l",
        root .. "/tests/run.lua",
      }
      vim.list_extend(cmd, files)
      local res = vim
        .system(cmd, {
          text = true,
          env = {
            ORG_TEST_WORKER = "",
            ORG_TEST_JOBS = "1",
            ORG_TEST_SHARD = s .. "/4",
            ORG_TEST_PERF = "",
            ORG_TEST_PROGRESS = "1",
            ORG_TEST_RESULT = "",
            ORG_TEST_RERUN_QUARANTINED = "",
            ORG_COVERAGE_DIR = "",
            XDG_DATA_HOME = dir .. "/data-" .. s,
          },
        })
        :wait(60000)
      local err = (res.stderr or ""):gsub("\r\n", "\n")
      eq(0, res.code, (res.stdout or "") .. err)
      local faces = 0
      for _ in err:gmatch("== emacs_faces_[^%s]+_spec%.lua") do
        faces = faces + 1
      end
      eq(1, faces, "shard " .. s .. " got " .. faces .. " faces specs:\n" .. err)
    end
    vim.fn.delete(dir, "rf")
  end)
end)
