local Reader = {}
Reader.__index = Reader

function Reader.new(data: buffer)
	local self = setmetatable({
		_data = data,
		_cursor = 0,
	}, Reader)

	return self
end

function Reader.read_u8(self)
	local value = buffer.readu8(self._data, self._cursor)
	self._cursor += 1

	return value
end

function Reader.read_u16(self)
	local value = buffer.readu16(self._data, self._cursor)
	self._cursor += 2

	return value
end

function Reader.read_u32(self)
	local value = buffer.readu32(self._data, self._cursor)
	self._cursor += 4

	return value
end

function Reader.read_i8(self)
	local value = buffer.readi8(self._data, self._cursor)
	self._cursor += 1

	return value
end

function Reader.read_i16(self)
	local value = buffer.readi16(self._data, self._cursor)
	self._cursor += 2

	return value
end

function Reader.read_i32(self)
	local value = buffer.readi32(self._data, self._cursor)
	self._cursor += 4

	return value
end

function Reader.read_f32(self)
	local value = buffer.readf32(self._data, self._cursor)
	self._cursor += 4

	return value
end

function Reader.read_f64(self)
	local value = buffer.readf64(self._data, self._cursor)
	self._cursor += 8

	return value
end

function Reader.read_string(self)
	local length = self:read_var_int()
	local value = buffer.readstring(self._data, self._cursor, length)
	self._cursor += length

	return value
end

function Reader.read_var_int(self)
	local result = 0
	local shift = 0

	local byte = 0
	repeat
		byte = self:read_u8()
		result = bit32.bor(bit32.lshift(bit32.band(byte, 127), shift), result)
		shift += 7
	until bit32.band(byte, 128)

	return result
end

function Reader.jump(self, offset: number)
	self._cursor += offset
end

return Reader
