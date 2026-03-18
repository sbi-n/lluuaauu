local Reader = require("./reader")

export type Proto = { any }

export type LuaState = {
	main_id: number,
	main: Proto,

	protos: { Proto },

	luau_version: number,
	types_version: number,
}

local function load(bytecode: buffer): LuaState
	local reader = Reader.new(bytecode)

	local luauVersion = reader:read_u8()
	local typesVersion = 0

	if luauVersion == 0 then
		error("Luau version mismatch")
	end

	if luauVersion < 3 or luauVersion > 6 then
		error(("bytecode version mismatch (expected [3..6], got %d)"):format(luauVersion))
	end

	if luauVersion >= 4 then
		typesVersion = reader:read_u8()

		if typesVersion < 1 or typesVersion > 3 then
			error(("bytecode type version mismatch (expected [1..3], got %d)"):format(typesVersion))
		end
	end

	-- strings table
	local stringCount = reader:read_var_int()
	local strings = table.create(stringCount)
	for _ = 1, stringCount do
		table.insert(strings, reader:read_string())
	end

	-- user data type remapping (useless so it just skip cursor)
	if typesVersion == 3 then
		local index = reader:read_u8()
		while index ~= 0 do
			reader:read_string()
			index = reader:read_u8()
		end
	end

	local protoCount = reader:read_var_int()
	local protos = table.create(protoCount)
	for steps = 1, protoCount do
		protos[steps] = {}
	end
	for steps = 1, protoCount do
		local proto = protos[steps]
		proto.max_stack_size = reader:read_u8()
		proto.num_params = reader:read_u8()
		proto.nups = reader:read_u8()
		proto.is_var_arg = reader:read_u8() ~= 0

		if luauVersion >= 4 then
			proto.flags = reader:read_u8()

			local typeSize = reader:read_var_int()
			reader:jump(typeSize)
		end


		local sizeCode = reader:read_var_int()
		local code = table.create(sizeCode)
		for _ = 1, sizeCode do
			table.insert(code, reader:read_u32())
		end

		proto.size_code = sizeCode
		proto.code = code
		proto.code_entry = code

		local sizeK = reader:read_var_int()
		local k = table.create(sizeK)
		for index = 1, sizeK do
			local kind = reader:read_u8()
			local value
			if kind == 0 then -- NIL
				value = nil
			elseif kind == 1 then -- BOOLEAN
				value = reader:read_u8() ~= 0
			elseif kind == 2 then -- NUMBER
				value = reader:read_f64()
			elseif kind == 3 then -- STRING
				value = strings[reader:read_var_int()]
			elseif kind == 4 then -- IMPORT
                value = reader:read_u32()
			elseif kind == 5 then -- TABLE
				local size = reader:read_var_int()
				value = table.create(size)
				for key = 1, size do
					table.insert(value, k[reader:read_var_int() + 1])
				end
			elseif kind == 6 then -- CLOSURE
				value = protos[reader:read_var_int() + 1]
			elseif kind == 7 then -- VECTOR
				value = {
					reader:read_f32(),
					reader:read_f32(),
					reader:read_f32(),
					reader:read_f32(),
				}
			else
				error("Unexpected constant kind")
			end

			k[index] = value
		end

		proto.size_k = sizeK
		proto.k = k

		local sizeP = reader:read_var_int()
		local p = table.create(sizeP)
		for _ = 1, sizeP do
			table.insert(p, protos[reader:read_var_int() + 1])
		end
		proto.p = p
		proto.size_p = sizeP

		proto.line_defined = reader:read_var_int()
		proto.debug_name = strings[reader:read_var_int() + 1]

		local lineInfo = reader:read_u8() ~= 0
		if lineInfo then
			local lineGapLog2 = reader:read_u8()
			local interval = bit32.rshift(sizeCode - 1, lineGapLog2) + 1
			-- local absLineInfo = bit32.band(sizeCode + 3, bit32.bnot(3))

			reader:jump(sizeCode + interval * 4)
		end

		local debugInfo = reader:read_u8()
		if debugInfo ~= 0 then
			for _ = 1, reader:read_var_int() do
				reader:read_string()
				reader:read_var_int()
				reader:read_var_int()
				reader:read_u8()
			end
			local sizeUpvalues = reader:read_var_int()
			local upvalues = table.create(sizeUpvalues)
			for _ = 1, sizeUpvalues do
				table.insert(upvalues, reader:read_string())
			end
		end

		proto.id = steps

		protos[steps] = proto
	end

	local mainId = reader:read_var_int()
	local main = protos[mainId + 1]

	return {
		main_id = mainId,
		main = main,

		protos = protos,

		luau_version = luauVersion,
		types_version = typesVersion,
	}
end

return load
