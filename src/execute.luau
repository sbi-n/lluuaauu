local Load = require("./load")

local opcodes = {
	-- NOP: noop
	LOP_NOP = 0,

	-- BREAK: debugger break
	LOP_BREAK = 1,

	-- LOADNIL: sets register to nil
	-- A: target register
	LOP_LOADNIL = 2,

	-- LOADB: sets register to boolean and jumps to a given short offset (used to compile comparison results into a boolean)
	-- A: target register
	-- B: value (0/1)
	-- C: jump offset
	LOP_LOADB = 3,

	-- LOADN: sets register to a number literal
	-- A: target register
	-- D: value (-32768..32767)
	LOP_LOADN = 4,

	-- LOADK: sets register to an entry from the constant table from the proto (number/vector/string)
	-- A: target register
	-- D: constant table index (0..32767)
	LOP_LOADK = 5,

	-- MOVE: move (copy) value from one register to another
	-- A: target register
	-- B: source register
	LOP_MOVE = 6,

	-- GETGLOBAL: load value from global table using constant string as a key
	-- A: target register
	-- C: predicted slot index (based on hash)
	-- AUX: constant table index
	LOP_GETGLOBAL = 7,

	-- SETGLOBAL: set value in global table using constant string as a key
	-- A: source register
	-- C: predicted slot index (based on hash)
	-- AUX: constant table index
	LOP_SETGLOBAL = 8,

	-- GETUPVAL: load upvalue from the upvalue table for the current function
	-- A: target register
	-- B: upvalue index
	LOP_GETUPVAL = 9,

	-- SETUPVAL: store value into the upvalue table for the current function
	-- A: target register
	-- B: upvalue index
	LOP_SETUPVAL = 10,

	-- CLOSEUPVALS: close (migrate to heap) all upvalues that were captured for registers >= target
	-- A: target register
	LOP_CLOSEUPVALS = 11,

	-- GETIMPORT: load imported global table global from the constant table
	-- A: target register
	-- D: constant table index (0..32767); we assume that imports are loaded into the constant table
	-- AUX: 3 10-bit indices of constant strings that, combined, constitute an import path; length of the path is set by the top 2 bits (1,2,3)
	LOP_GETIMPORT = 12,

	-- GETTABLE: load value from table into target register using key from register
	-- A: target register
	-- B: table register
	-- C: index register
	LOP_GETTABLE = 13,

	-- SETTABLE: store source register into table using key from register
	-- A: source register
	-- B: table register
	-- C: index register
	LOP_SETTABLE = 14,

	-- GETTABLEKS: load value from table into target register using constant string as a key
	-- A: target register
	-- B: table register
	-- C: predicted slot index (based on hash)
	-- AUX: constant table index
	LOP_GETTABLEKS = 15,

	-- SETTABLEKS: store source register into table using constant string as a key
	-- A: source register
	-- B: table register
	-- C: predicted slot index (based on hash)
	-- AUX: constant table index
	LOP_SETTABLEKS = 16,

	-- GETTABLEN: load value from table into target register using small integer index as a key
	-- A: target register
	-- B: table register
	-- C: index-1 (index is 1..256)
	LOP_GETTABLEN = 17,

	-- SETTABLEN: store source register into table using small integer index as a key
	-- A: source register
	-- B: table register
	-- C: index-1 (index is 1..256)
	LOP_SETTABLEN = 18,

	-- NEWCLOSURE: create closure from a child proto; followed by a CAPTURE instruction for each upvalue
	-- A: target register
	-- D: child proto index (0..32767)
	LOP_NEWCLOSURE = 19,

	-- NAMECALL: prepare to call specified method by name by loading function from source register using constant index into target register and copying source register into target register + 1
	-- A: target register
	-- B: source register
	-- C: predicted slot index (based on hash)
	-- AUX: constant table index
	-- Note that this instruction must be followed directly by CALL; it prepares the arguments
	-- This instruction is roughly equivalent to GETTABLEKS + MOVE pair, but we need a special instruction to support custom __namecall metamethod
	LOP_NAMECALL = 20,

	-- CALL: call specified function
	-- A: register where the function object lives, followed by arguments; results are placed starting from the same register
	-- B: argument count + 1, or 0 to preserve all arguments up to top (MULTRET)
	-- C: result count + 1, or 0 to preserve all values and adjust top (MULTRET)
	LOP_CALL = 21,

	-- RETURN: returns specified values from the function
	-- A: register where the returned values start
	-- B: number of returned values + 1, or 0 to return all values up to top (MULTRET)
	LOP_RETURN = 22,

	-- JUMP: jumps to target offset
	-- D: jump offset (-32768..32767; 0 means "next instruction" aka "don't jump")
	LOP_JUMP = 23,

	-- JUMPBACK: jumps to target offset; this is equivalent to JUMP but is used as a safepoint to be able to interrupt while/repeat loops
	-- D: jump offset (-32768..32767; 0 means "next instruction" aka "don't jump")
	LOP_JUMPBACK = 24,

	-- JUMPIF: jumps to target offset if register is not nil/false
	-- A: source register
	-- D: jump offset (-32768..32767; 0 means "next instruction" aka "don't jump")
	LOP_JUMPIF = 25,

	-- JUMPIFNOT: jumps to target offset if register is nil/false
	-- A: source register
	-- D: jump offset (-32768..32767; 0 means "next instruction" aka "don't jump")
	LOP_JUMPIFNOT = 26,

	-- JUMPIFEQ, JUMPIFLE, JUMPIFLT, JUMPIFNOTEQ, JUMPIFNOTLE, JUMPIFNOTLT: jumps to target offset if the comparison is true (or false, for NOT variants)
	-- A: source register 1
	-- D: jump offset (-32768..32767; 1 means "next instruction" aka "don't jump")
	-- AUX: source register 2
	LOP_JUMPIFEQ = 27,
	LOP_JUMPIFLE = 28,
	LOP_JUMPIFLT = 29,
	LOP_JUMPIFNOTEQ = 30,
	LOP_JUMPIFNOTLE = 31,
	LOP_JUMPIFNOTLT = 32,

	-- ADD, SUB, MUL, DIV, MOD, POW: compute arithmetic operation between two source registers and put the result into target register
	-- A: target register
	-- B: source register 1
	-- C: source register 2
	LOP_ADD = 33,
	LOP_SUB = 34,
	LOP_MUL = 35,
	LOP_DIV = 36,
	LOP_MOD = 37,
	LOP_POW = 38,

	-- ADDK, SUBK, MULK, DIVK, MODK, POWK: compute arithmetic operation between the source register and a constant and put the result into target register
	-- A: target register
	-- B: source register
	-- C: constant table index (0..255); must refer to a number
	LOP_ADDK = 39,
	LOP_SUBK = 40,
	LOP_MULK = 41,
	LOP_DIVK = 42,
	LOP_MODK = 43,
	LOP_POWK = 44,

	-- AND, OR: perform `and` or `or` operation (selecting first or second register based on whether the first one is truthy) and put the result into target register
	-- A: target register
	-- B: source register 1
	-- C: source register 2
	LOP_AND = 45,
	LOP_OR = 46,

	-- ANDK, ORK: perform `and` or `or` operation (selecting source register or constant based on whether the source register is truthy) and put the result into target register
	-- A: target register
	-- B: source register
	-- C: constant table index (0..255)
	LOP_ANDK = 47,
	LOP_ORK = 48,

	-- CONCAT: concatenate all strings between B and C (inclusive) and put the result into A
	-- A: target register
	-- B: source register start
	-- C: source register end
	LOP_CONCAT = 49,

	-- NOT, MINUS, LENGTH: compute unary operation for source register and put the result into target register
	-- A: target register
	-- B: source register
	LOP_NOT = 50,
	LOP_MINUS = 51,
	LOP_LENGTH = 52,

	-- NEWTABLE: create table in target register
	-- A: target register
	-- B: table size, stored as 0 for v=0 and ceil(log2(v))+1 for v!=0
	-- AUX: array size
	LOP_NEWTABLE = 53,

	-- DUPTABLE: duplicate table using the constant table template to target register
	-- A: target register
	-- D: constant table index (0..32767)
	LOP_DUPTABLE = 54,

	-- SETLIST: set a list of values to table in target register
	-- A: target register
	-- B: source register start
	-- C: value count + 1, or 0 to use all values up to top (MULTRET)
	-- AUX: table index to start from
	LOP_SETLIST = 55,

	-- FORNPREP: prepare a numeric for loop, jump over the loop if first iteration doesn't need to run
	-- A: target register; numeric for loops assume a register layout [limit, step, index, variable]
	-- D: jump offset (-32768..32767)
	-- limit/step are immutable, index isn't visible to user code since it's copied into variable
	LOP_FORNPREP = 56,

	-- FORNLOOP: adjust loop variables for one iteration, jump back to the loop header if loop needs to continue
	-- A: target register; see FORNPREP for register layout
	-- D: jump offset (-32768..32767)
	LOP_FORNLOOP = 57,

	-- FORGLOOP: adjust loop variables for one iteration of a generic for loop, jump back to the loop header if loop needs to continue
	-- A: target register; generic for loops assume a register layout [generator, state, index, variables...]
	-- D: jump offset (-32768..32767)
	-- AUX: variable count (1..255) in the low 8 bits, high bit indicates whether to use ipairs-style traversal in the fast path
	-- loop variables are adjusted by calling generator(state, index) and expecting it to return a tuple that's copied to the user variables
	-- the first variable is then copied into index; generator/state are immutable, index isn't visible to user code
	LOP_FORGLOOP = 58,

	-- FORGPREP_INEXT: prepare FORGLOOP with 2 output variables (no AUX encoding), assuming generator is luaB_inext, and jump to FORGLOOP
	-- A: target register (see FORGLOOP for register layout)
	-- D: jump offset (-32768..32767)
	LOP_FORGPREP_INEXT = 59,

	-- FASTCALL3: perform a fast call of a built-in function using 3 register arguments
	-- A: builtin function id (see LuauBuiltinFunction)
	-- B: source argument register
	-- C: jump offset to get to following CALL
	-- AUX: source register 2 in least-significant byte
	-- AUX: source register 3 in second least-significant byte
	LOP_FASTCALL3 = 60,

	-- FORGPREP_NEXT: prepare FORGLOOP with 2 output variables (no AUX encoding), assuming generator is luaB_next, and jump to FORGLOOP
	-- A: target register (see FORGLOOP for register layout)
	-- D: jump offset (-32768..32767)
	LOP_FORGPREP_NEXT = 61,

	-- NATIVECALL: start executing new function in native code
	-- this is a pseudo-instruction that is never emitted by bytecode compiler, but can be constructed at runtime to accelerate native code dispatch
	LOP_NATIVECALL = 62,

	-- GETVARARGS: copy variables into the target register from vararg storage for current function
	-- A: target register
	-- B: variable count + 1, or 0 to copy all variables and adjust top (MULTRET)
	LOP_GETVARARGS = 63,

	-- DUPCLOSURE: create closure from a pre-created function object (reusing it unless environments diverge)
	-- A: target register
	-- D: constant table index (0..32767)
	LOP_DUPCLOSURE = 64,

	-- PREPVARARGS: prepare stack for variadic functions so that GETVARARGS works correctly
	-- A: number of fixed arguments
	LOP_PREPVARARGS = 65,

	-- LOADKX: sets register to an entry from the constant table from the proto (number/string)
	-- A: target register
	-- AUX: constant table index
	LOP_LOADKX = 66,

	-- JUMPX: jumps to the target offset; like JUMPBACK, supports interruption
	-- E: jump offset (-2^23..2^23; 0 means "next instruction" aka "don't jump")
	LOP_JUMPX = 67,

	-- FASTCALL: perform a fast call of a built-in function
	-- A: builtin function id (see LuauBuiltinFunction)
	-- C: jump offset to get to following CALL
	-- FASTCALL is followed by one of (GETIMPORT, MOVE, GETUPVAL) instructions and by CALL instruction
	-- This is necessary so that if FASTCALL can't perform the call inline, it can continue normal execution
	-- If FASTCALL *can* perform the call, it jumps over the instructions *and* over the next CALL
	-- Note that FASTCALL will read the actual call arguments, such as argument/result registers and counts, from the CALL instruction
	LOP_FASTCALL = 68,

	-- COVERAGE: update coverage information stored in the instruction
	-- E: hit count for the instruction (0..2^23-1)
	-- The hit count is incremented by VM every time the instruction is executed, and saturates at 2^23-1
	LOP_COVERAGE = 69,

	-- CAPTURE: capture a local or an upvalue as an upvalue into a newly created closure; only valid after NEWCLOSURE
	-- A: capture type, see LuauCaptureType
	-- B: source register (for VAL/REF) or upvalue index (for UPVAL/UPREF)
	LOP_CAPTURE = 70,

	-- SUBRK, DIVRK: compute arithmetic operation between the constant and a source register and put the result into target register
	-- A: target register
	-- B: constant table index (0..255); must refer to a number
	-- C: source register
	LOP_SUBRK = 71,
	LOP_DIVRK = 72,

	-- FASTCALL1: perform a fast call of a built-in function using 1 register argument
	-- A: builtin function id (see LuauBuiltinFunction)
	-- B: source argument register
	-- C: jump offset to get to following CALL
	LOP_FASTCALL1 = 73,

	-- FASTCALL2: perform a fast call of a built-in function using 2 register arguments
	-- A: builtin function id (see LuauBuiltinFunction)
	-- B: source argument register
	-- C: jump offset to get to following CALL
	-- AUX: source register 2 in least-significant byte
	LOP_FASTCALL2 = 74,

	-- FASTCALL2K: perform a fast call of a built-in function using 1 register argument and 1 constant argument
	-- A: builtin function id (see LuauBuiltinFunction)
	-- B: source argument register
	-- C: jump offset to get to following CALL
	-- AUX: constant index
	LOP_FASTCALL2K = 75,

	-- FORGPREP: prepare loop variables for a generic for loop, jump to the loop backedge unconditionally
	-- A: target register; generic for loops assume a register layout [generator, state, index, variables...]
	-- D: jump offset (-32768..32767)
	LOP_FORGPREP = 76,

	-- JUMPXEQKNIL, JUMPXEQKB: jumps to target offset if the comparison with constant is true (or false, see AUX)
	-- A: source register 1
	-- D: jump offset (-32768..32767; 1 means "next instruction" aka "don't jump")
	-- AUX: constant value (for boolean) in low bit, NOT flag (that flips comparison result) in high bit
	LOP_JUMPXEQKNIL = 77,
	LOP_JUMPXEQKB = 78,

	-- JUMPXEQKN, JUMPXEQKS: jumps to target offset if the comparison with constant is true (or false, see AUX)
	-- A: source register 1
	-- D: jump offset (-32768..32767; 1 means "next instruction" aka "don't jump")
	-- AUX: constant table index in low 24 bits, NOT flag (that flips comparison result) in high bit
	LOP_JUMPXEQKN = 79,
	LOP_JUMPXEQKS = 80,

	-- IDIV: compute floor division between two source registers and put the result into target register
	-- A: target register
	-- B: source register 1
	-- C: source register 2
	LOP_IDIV = 81,

	-- IDIVK compute floor division between the source register and a constant and put the result into target register
	-- A: target register
	-- B: source register
	-- C: constant table index (0..255)
	LOP_IDIVK = 82,

	-- Enum entry for number of opcodes, not a valid opcode by itself!
	LOP__COUNT = 83,
}

local function deep_clone(t: {})
	local new = table.clone(t)
	for key, value in new do
		new[key] = (typeof(new) == "table") and deep_clone(value) or value
	end

	return new
end

local function get_opcode_name(opcode: number)
	for name, code in opcodes do
		if code == opcode then
			return name
		end
	end
end

local function execute(state: Load.LuaState, env: {})
	local function wrap_closure(proto, upvalues)
		local function run_proto(proto, upvalues, ...)
			local k = proto.k
			local stack = {}
			local pc = 1
			local top = -1

			local args = table.pack(...)
			table.move(args, 1, args.n, 0, stack)

			while proto.code[pc] do
				local instruction = proto.code[pc]
				local aux = proto.code[pc + 1]
				local opcode = bit32.band(instruction, 0xFF)
				local a = bit32.band(bit32.rshift(instruction, 8), 0xFF)
				local b = bit32.band(bit32.rshift(instruction, 16), 0xFF)
				local c = bit32.band(bit32.rshift(instruction, 24), 0xFF)

				local temp_d = bit32.rshift(instruction, 16)
				local temp_e = bit32.rshift(instruction, 8)
				local d = if temp_d < 0x8000 then temp_d else temp_d - 0x10000
				local e = if temp_e < 0x800000 then temp_e else temp_e - 0x1000000

				--print(get_opcode_name(opcode), proto.id)

				pc += 1

				if opcode == opcodes.LOP_NOP then
					assert(instruction == 0)
				elseif opcode == opcodes.LOP_LOADNIL then
					stack[a] = nil
				elseif opcode == opcodes.LOP_LOADB then
					stack[a] = b ~= 0
				elseif opcode == opcodes.LOP_LOADN then
					stack[a] = d
				elseif opcode == opcodes.LOP_LOADK then
					stack[a] = k[d + 1]
				elseif opcode == opcodes.LOP_MOVE then
					stack[a] = stack[b]
				elseif opcode == opcodes.LOP_GETGLOBAL then
					stack[a] = env[k[aux]]
					pc += 1
				elseif opcode == opcodes.LOP_SETGLOBAL then
					env[k[aux]] = stack[a]
					pc += 1
				elseif opcode == opcodes.LOP_GETUPVAL then
					print("GETUPVAL")
				elseif opcode == opcodes.LOP_SETUPVAL then
					print("SETUPVAL")
				elseif opcode == opcodes.LOP_CLOSEUPVALS then
					print("CLOSEUPVAL")
				elseif opcode == opcodes.LOP_GETIMPORT then
					local count = bit32.rshift(aux, 30)
					local k0 = k[bit32.band(bit32.rshift(aux, 20), 0x3FF) + 1]
					local k1 = k[bit32.band(bit32.rshift(aux, 10), 0x3FF) + 1]
					local k2 = k[bit32.band(bit32.rshift(aux, 0), 0x3FF) + 1]

					if count == 1 then
						stack[a] = env[k0]
					elseif count == 2 then
						stack[a] = env[k0][k1]
					elseif count == 3 then
						stack[a] = env[k0][k1][k2]
					end

					pc += 1
				elseif opcode == opcodes.LOP_GETTABLEKS then
					stack[a] = stack[b][k[aux]]
					pc += 1
				elseif opcode == opcodes.LOP_SETTABLEKS then
					stack[b][k[aux]] = stack[a]
					pc += 1
				elseif opcode == opcodes.LOP_GETTABLE then
					stack[a] = stack[b][stack[c]]
				elseif opcode == opcodes.LOP_SETTABLE then
					stack[b][stack[c]] = stack[a]
				elseif opcode == opcodes.LOP_GETTABLEN then
					stack[a] = stack[b][c + 1]
				elseif opcode == opcodes.LOP_SETTABLEN then
					stack[b][c + 1] = stack[a]
				elseif opcode == opcodes.LOP_NEWCLOSURE then
					stack[a] = wrap_closure(state.protos[d + 1], upvalues)
				-- 클로저를 건네줄 매개변수를 래핑한 함수를 스택에 넣어야함
				elseif opcode == opcodes.LOP_NAMECALL then
					-- top 바꿔줘야함
					print("NAMECALL")
				elseif opcode == opcodes.LOP_CALL then
					local closure = stack[a]
					local num_args = b == 0 and top - a or b - 1

					local returns = table.pack(closure(table.unpack(stack, a + 1, a + num_args)))
					local num_rets = returns.n

					if c == 0 then
						top = num_rets + a - 1
					else
						num_rets = c - 1
					end

					table.move(returns, 1, num_rets, a, stack)
				elseif opcode == opcodes.LOP_RETURN then -- 이거 고쳐야함
					local num_returns = b == 0 and top - a + 1 or b - 1
					return table.unpack(stack, a, a - 1 + num_returns)
				elseif opcode == opcodes.LOP_JUMP then
					pc += d
				elseif opcode == opcodes.LOP_JUMPIF then
					pc += stack[a] and 0 or d
				elseif opcode == opcodes.LOP_JUMPIFNOT then
					pc += stack[a] and d or 0
				elseif opcode == opcodes.LOP_JUMPIFEQ then
					pc += stack[a] == stack[aux] and d or 0
				elseif opcode == opcodes.LOP_JUMPIFNOTEQ then
					pc += stack[a] == stack[aux] and 0 or d
				elseif opcode == opcodes.LOP_JUMPIFLE then
					pc += stack[a] <= stack[aux] and d or 0
				elseif opcode == opcodes.LOP_JUMPIFLT then
					pc += stack[a] < stack[aux] and d or 0
				elseif opcode == opcodes.LOP_JUMPIFNOTLE then
					pc += stack[a] <= stack[aux] and 0 or d
				elseif opcode == opcodes.LOP_JUMPIFNOTLT then
					pc += stack[a] < stack[aux] and 0 or d
				elseif opcode == opcodes.LOP_ADD then
					stack[a] = stack[b] + stack[c]
				elseif opcode == opcodes.LOP_SUB then
					stack[a] = stack[b] - stack[c]
				elseif opcode == opcodes.LOP_MUL then
					stack[a] = stack[b] * stack[c]
				elseif opcode == opcodes.LOP_DIV then
					stack[a] = stack[b] / stack[c]
				elseif opcode == opcodes.LOP_IDIV then
					stack[a] = stack[b] // stack[c]
				elseif opcode == opcodes.LOP_MOD then
					stack[a] = stack[b] % stack[c]
				elseif opcode == opcodes.LOP_POW then
					stack[a] = stack[b] ^ stack[c]
				elseif opcode == opcodes.LOP_ADDK then
					stack[a] = stack[b] + k[c + 1]
				elseif opcode == opcodes.LOP_SUBK then
					stack[a] = stack[b] - k[c + 1]
				elseif opcode == opcodes.LOP_MULK then
					stack[a] = stack[b] * k[c + 1]
				elseif opcode == opcodes.LOP_DIVK then
					stack[a] = stack[b] / k[c + 1]
				elseif opcode == opcodes.LOP_IDIVK then
					stack[a] = stack[b] // k[c + 1]
				elseif opcode == opcodes.LOP_MODK then
					stack[a] = stack[b] % k[c + 1]
				elseif opcode == opcodes.LOP_POWK then
					stack[a] = stack[b] ^ k[c + 1]
				elseif opcode == opcodes.LOP_AND then
					stack[a] = stack[b] and stack[c]
				elseif opcode == opcodes.LOP_OR then
					stack[a] = stack[b] or stack[c]
				elseif opcode == opcodes.LOP_ANDK then
					stack[a] = stack[b] and k[c]
				elseif opcode == opcodes.LOP_ORK then
					stack[a] = stack[b] or k[c]
				elseif opcode == opcodes.LOP_CONCAT then
					stack[a] = stack[b] .. stack[c]
				elseif opcode == opcodes.LOP_NOT then
					stack[a] = not stack[b]
				elseif opcode == opcodes.LOP_MINUS then
					stack[a] = -stack[b]
				elseif opcode == opcodes.LOP_LENGTH then
					stack[a] = #stack[b]
				elseif opcode == opcodes.LOP_NEWTABLE then
					stack[a] = table.create(aux)
					pc += 1
				elseif opcode == opcodes.LOP_DUPTABLE then
					stack[a] = deep_clone(k[d + 1])
				elseif opcode == opcodes.LOP_SETLIST then
					table.move(stack, b, b + c - 1, aux, stack)
					pc += 1
				elseif opcode == opcodes.LOP_FORNPREP then
					local limit = assert(tonumber(stack[a]), "Limit must be number")
					local step = assert(tonumber(stack[a + 1]), "Step must be number")
					local index = assert(tonumber(stack[a + 2]), "Index must be number")

					stack[a] = limit
					stack[a + 1] = step
					stack[a + 2] = index

					pc += (if step > 0 then index <= limit else limit <= index) and 0 or d
				elseif opcode == opcodes.LOP_FORNLOOP then
					local limit = stack[a]
					local step = stack[a + 1]
					local index = stack[a + 2] + step

					stack[a + 2] = index

					if if step > 0 then index <= limit else limit <= index then
						pc += d
					end
				elseif opcode == opcodes.LOP_FORGPREP then
					print("FORGPREP")
				elseif opcode == opcodes.LOP_FORGLOOP then -- fiu 보고 top 변경 바꾸셈
					print("FORGLOOP")
				elseif opcode == opcodes.LOP_FORGPREP_INEXT then
					print("FORGPREP_INEXT")
				elseif opcode == opcodes.LOP_FORGPREP_NEXT then
					print("FORGPREP_NEXT")
				elseif opcode == opcodes.LOP_NATIVECALL then
					error("NATIVECALL") -- 이건 애초에 있을 이유가 없음
				elseif opcode == opcodes.LOP_GETVARARGS then
					local len_varargs = b - 1

					if b == 0 then
						len_varargs = select("#", ...)
						top = a + len_varargs - 1
					end

					table.move({ ... }, 1, len_varargs, a, stack)
				elseif opcode == opcodes.LOP_DUPCLOSURE then
					stack[a] = wrap_closure(k[d + 1], upvalues)
				elseif opcode == opcodes.LOP_PREPVARARGS then
					-- print("PREPVARARGS")
				elseif opcode == opcodes.LOP_JUMPBACK then
					print("INTERRUPT!")
				elseif opcode == opcodes.LOP_LOADKX then
					stack[a] = k[aux]
					pc += 1
				elseif opcode == opcodes.LOP_JUMPX then
					print("INTERRUPT!")
					pc += e
				elseif opcode == opcodes.LOP_FASTCALL then
					continue
				elseif opcode == opcodes.LOP_COVERAGE then
					continue
				elseif opcode == opcodes.LOP_CAPTURE then
					continue
				elseif opcode == opcodes.LOP_SUBRK then
					stack[a] = k[b] - stack[c]
				elseif opcode == opcodes.LOP_DIVRK then
					stack[a] = k[b] / stack[c]
				elseif opcode == opcodes.LOP_FASTCALL1 then
					continue
				elseif opcode == opcodes.LOP_FASTCALL2 then
					continue
				elseif opcode == opcodes.LOP_FASTCALL2K then
					continue
				elseif opcode == opcodes.LOP_FASTCALL3 then
					continue
				elseif opcode == opcodes.LOP_BREAK then
					print("BREAK")
				elseif opcode == opcodes.LOP_JUMPXEQKNIL then
					local kn = bit32.extract(aux, 31, 1) == 1
					pc += (stack[a] == nil) ~= kn and d or 1
				elseif opcode == opcodes.LOP_JUMPXEQKB then
					local kv = bit32.extract(aux, 0, 1) == 1
					local kn = bit32.extract(aux, 31, 1) == 1
					pc += (stack[a] == kv) ~= kn and d or 1
				elseif opcode == opcodes.LOP_JUMPXEQKN then
					local kv = k[bit32.extract(aux, 0, 24) + 1]
					local kn = bit32.extract(aux, 31, 1) == 1

					pc += (stack[a] == kv) ~= kn and d or 1
				elseif opcode == opcodes.LOP_JUMPXEQKS then
					local kv = k[bit32.extract(aux, 0, 24) + 1]
					local kn = bit32.extract(aux, 31, 1) == 1

					pc += (stack[a] == kv) ~= kn and d or 1
				else
					local code_name = "UNKNOWN"
					for name, code in opcodes do
						if code == opcode then
							code_name = name
						end
					end
					error(`Unknown instruction {code_name}`)
				end
			end
		end

		return function(...)
			return run_proto(proto, upvalues, ...)
		end
	end

	return wrap_closure(state.main, {})()
end

return execute
