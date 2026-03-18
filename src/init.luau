

local result = {
    load = require("@self/load"),
    execute = require("@self/execute")
}

local Fs = require("@lute/fs")

local context = result.load(buffer.fromstring(Fs.read(Fs.open("./result.bin", "r"))))
local env = {
    print = print,
    math = math
}

print("실행 반환값:", result.execute(context, {
    print = print,
    math = math
}))

return result