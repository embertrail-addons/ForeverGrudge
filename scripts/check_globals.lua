-- Lists every global a Lua file reads or writes that .luacheckrc does not allow.
-- Works without luacheck: compiles each file, then reads GETGLOBAL / SETGLOBAL from the
-- Lua 5.1 bytecode. Run from the addon folder: lua5.1 scripts/check_globals.lua Core/*.lua UI/*.lua
local STD = {}
for name in ([[_G _VERSION arg assert collectgarbage coroutine debug dofile error gcinfo getfenv getmetatable io ipairs
    load loadfile loadstring math module newproxy next os package pairs pcall print rawequal rawget rawset require select
    setfenv setmetatable string table tonumber tostring type unpack xpcall]]):gmatch("%S+") do STD[name] = true end

local config = {}
setfenv(assert(loadfile(".luacheckrc")), config)()
local readable, writable = {}, {}
for name in pairs(STD) do readable[name] = true end
for _, name in ipairs(config.globals or {}) do readable[name], writable[name] = true, true end
for _, name in ipairs(config.read_globals or {}) do readable[name] = true end

-- Minimal reader for the Lua 5.1 chunk format.
local function Reader(data)
    local position, header = 13, {data:byte(1, 12)}
    local intSize, sizeSize, numberSize = header[8], header[9], header[11]
    assert(header[5] == 0x51 and header[7] == 1, "Lua 5.1 little-endian bytecode expected")
    local reader = {}
    function reader.byte() position = position + 1 return data:byte(position - 1) end
    local function Unsigned(size)
        local value, scale = 0, 1
        for index = 0, size - 1 do value = value + data:byte(position + index) * scale scale = scale * 256 end
        position = position + size
        return value
    end
    function reader.int() return Unsigned(intSize) end
    function reader.size() return Unsigned(sizeSize) end
    function reader.instruction() return Unsigned(4) end
    function reader.skip(count) position = position + count end
    function reader.string()
        local length = reader.size()
        if length == 0 then return nil end
        local text = data:sub(position, position + length - 2)
        position = position + length
        return text
    end
    reader.numberSize = numberSize
    return reader
end

local function Function(reader, found)
    reader.string()
    reader.int() reader.int()
    reader.skip(4)
    local code = {}
    for index = 1, reader.int() do code[index] = reader.instruction() end
    local constants = {}
    for index = 1, reader.int() do
        local kind = reader.byte()
        if kind == 1 then reader.skip(1)
        elseif kind == 3 then reader.skip(reader.numberSize)
        elseif kind == 4 then constants[index - 1] = reader.string() end
    end
    for _, instruction in ipairs(code) do
        local op = instruction % 64
        local bx = math.floor(instruction / 16384)
        if op == 5 or op == 7 then found[#found + 1] = {name = constants[bx], write = op == 7} end
    end
    for _ = 1, reader.int() do Function(reader, found) end
    reader.skip(reader.int() * 4)
    for _ = 1, reader.int() do reader.string() reader.int() reader.int() end
    for _ = 1, reader.int() do reader.string() end
end

local problems = 0
for _, path in ipairs(arg) do
    local chunk = assert(loadfile(path))
    local found = {}
    Function(Reader(string.dump(chunk)), found)
    local reported = {}
    for _, use in ipairs(found) do
        local allowed = use.write and writable[use.name] or (not use.write and readable[use.name])
        local id = tostring(use.name) .. (use.write and "=" or "")
        if not allowed and not reported[id] then
            reported[id] = true
            problems = problems + 1
            print(("%s: %s global %s"):format(path, use.write and "sets" or "reads", tostring(use.name)))
        end
    end
end
print(problems == 0 and "globals ok" or (problems .. " global problem(s)"))
if problems > 0 then error("undeclared globals", 0) end
