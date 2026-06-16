local M = {}

local sbox = {
    [0]=
    0x63,0x7c,0x77,0x7b,0xf2,0x6b,0x6f,0xc5,0x30,0x01,0x67,0x2b,0xfe,0xd7,0xab,0x76,
    0xca,0x82,0xc9,0x7d,0xfa,0x59,0x47,0xf0,0xad,0xd4,0xa2,0xaf,0x9c,0xa4,0x72,0xc0,
    0xb7,0xfd,0x93,0x26,0x36,0x3f,0xf7,0xcc,0x34,0xa5,0xe5,0xf1,0x71,0xd8,0x31,0x15,
    0x04,0xc7,0x23,0xc3,0x18,0x96,0x05,0x9a,0x07,0x12,0x80,0xe2,0xeb,0x27,0xb2,0x75,
    0x09,0x83,0x2c,0x1a,0x1b,0x6e,0x5a,0xa0,0x52,0x3b,0xd6,0xb3,0x29,0xe3,0x2f,0x84,
    0x53,0xd1,0x00,0xed,0x20,0xfc,0xb1,0x5b,0x6a,0xcb,0xbe,0x39,0x4a,0x4c,0x58,0xcf,
    0xd0,0xef,0xaa,0xfb,0x43,0x4d,0x33,0x85,0x45,0xf9,0x02,0x7f,0x50,0x3c,0x9f,0xa8,
    0x51,0xa3,0x40,0x8f,0x92,0x9d,0x38,0xf5,0xbc,0xb6,0xda,0x21,0x10,0xff,0xf3,0xd2,
    0xcd,0x0c,0x13,0xec,0x5f,0x97,0x44,0x17,0xc4,0xa7,0x7e,0x3d,0x64,0x5d,0x19,0x73,
    0x60,0x81,0x4f,0xdc,0x22,0x2a,0x90,0x88,0x46,0xee,0xb8,0x14,0xde,0x5e,0x0b,0xdb,
    0xe0,0x32,0x3a,0x0a,0x49,0x06,0x24,0x5c,0xc2,0xd3,0xac,0x62,0x91,0x95,0xe4,0x79,
    0xe7,0xc8,0x37,0x6d,0x8d,0xd5,0x4e,0xa9,0x6c,0x56,0xf4,0xea,0x65,0x7a,0xae,0x08,
    0xba,0x78,0x25,0x2e,0x1c,0xa6,0xb4,0xc6,0xe8,0xdd,0x74,0x1f,0x4b,0xbd,0x8b,0x8a,
    0x70,0x3e,0xb5,0x66,0x48,0x03,0xf6,0x0e,0x61,0x35,0x57,0xb9,0x86,0xc1,0x1d,0x9e,
    0xe1,0xf8,0x98,0x11,0x69,0xd9,0x8e,0x94,0x9b,0x1e,0x87,0xe9,0xce,0x55,0x28,0xdf,
    0x8c,0xa1,0x89,0x0d,0xbf,0xe6,0x42,0x68,0x41,0x99,0x2d,0x0f,0xb0,0x54,0xbb,0x16,
}

local inv_sbox = {}
for i = 0, 255 do
    inv_sbox[sbox[i]] = i
end

-- round constants, just keep doubling in GF(2^8)
local rcon = { [1] = 0x01 }
for i = 2, 14 do
    local prev = rcon[i - 1]
    local hi = (prev >> 7) & 1
    local nxt = (prev << 1) & 0xff
    if hi == 1 then
        nxt = nxt ~ 0x1b
    end
    rcon[i] = nxt
end

-- galois field multiply, the usual peasant trick
local function gmul(a, b)
    local p = 0
    for _ = 0, 7 do
        if (b & 1) == 1 then
            p = p ~ a
        end
        local hi = a & 0x80
        a = (a << 1) & 0xff
        if hi == 0x80 then
            a = a ~ 0x1b
        end
        b = b >> 1
    end
    return p
end

local function sub_word(word)
    local b0 = sbox[(word >> 24) & 0xff]
    local b1 = sbox[(word >> 16) & 0xff]
    local b2 = sbox[(word >> 8) & 0xff]
    local b3 = sbox[word & 0xff]
    return b0 << 24 | b1 << 16 | b2 << 8 | b3
end

local function key_expand(key)
    assert(#key == 32, "key must be 32 bytes")

    local w = {}
    for i = 0, 7 do
        w[i] = key[i*4+1] << 24 | key[i*4+2] << 16 | key[i*4+3] << 8 | key[i*4+4]
    end

    for i = 8, 59 do
        local temp = w[i - 1]
        local m = i % 8
        if m == 0 then
            -- rotword then subword then xor the round const in
            temp = ((temp << 8) & 0xffffffff) | (temp >> 24)
            temp = sub_word(temp)
            temp = temp ~ ((rcon[i // 8] & 0xff) << 24)
        elseif m == 4 then
            temp = sub_word(temp)
        end
        w[i] = w[i - 8] ~ temp
    end

    -- slice the 60 words back into 15 round keys of 16 bytes each
    local rk = {}
    for r = 0, 14 do
        rk[r + 1] = {}
        for c = 0, 3 do
            local word = w[r*4 + c]
            rk[r + 1][c*4 + 1] = (word >> 24) & 0xff
            rk[r + 1][c*4 + 2] = (word >> 16) & 0xff
            rk[r + 1][c*4 + 3] = (word >> 8) & 0xff
            rk[r + 1][c*4 + 4] = word & 0xff
        end
    end
    return rk
end

local function sub_bytes(s)
    for i = 1, 16 do
        s[i] = sbox[s[i]]
    end
end

local function inv_sub_bytes(s)
    for i = 1, 16 do
        s[i] = inv_sbox[s[i]]
    end
end

local function shift_rows(s)
    local t = s[2]; s[2] = s[6]; s[6] = s[10]; s[10] = s[14]; s[14] = t
    t = s[3]; s[3] = s[11]; s[11] = t
    t = s[7]; s[7] = s[15]; s[15] = t
    t = s[16]; s[16] = s[12]; s[12] = s[8]; s[8] = s[4]; s[4] = t
end

local function inv_shift_rows(s)
    local t = s[14]; s[14] = s[10]; s[10] = s[6]; s[6] = s[2]; s[2] = t
    t = s[3]; s[3] = s[11]; s[11] = t
    t = s[7]; s[7] = s[15]; s[15] = t
    t = s[4]; s[4] = s[8]; s[8] = s[12]; s[12] = s[16]; s[16] = t
end

local function mix_columns(s)
    for c = 0, 3 do
        local i = c*4 + 1
        local a0, a1, a2, a3 = s[i], s[i+1], s[i+2], s[i+3]
        s[i]   = gmul(a0,2) ~ gmul(a1,3) ~ a2 ~ a3
        s[i+1] = a0 ~ gmul(a1,2) ~ gmul(a2,3) ~ a3
        s[i+2] = a0 ~ a1 ~ gmul(a2,2) ~ gmul(a3,3)
        s[i+3] = gmul(a0,3) ~ a1 ~ a2 ~ gmul(a3,2)
    end
end

local function inv_mix_columns(s)
    for c = 0, 3 do
        local i = c*4 + 1
        local a0, a1, a2, a3 = s[i], s[i+1], s[i+2], s[i+3]
        s[i]   = gmul(a0,0x0e) ~ gmul(a1,0x0b) ~ gmul(a2,0x0d) ~ gmul(a3,0x09)
        s[i+1] = gmul(a0,0x09) ~ gmul(a1,0x0e) ~ gmul(a2,0x0b) ~ gmul(a3,0x0d)
        s[i+2] = gmul(a0,0x0d) ~ gmul(a1,0x09) ~ gmul(a2,0x0e) ~ gmul(a3,0x0b)
        s[i+3] = gmul(a0,0x0b) ~ gmul(a1,0x0d) ~ gmul(a2,0x09) ~ gmul(a3,0x0e)
    end
end

local function add_round_key(s, rk)
    for i = 1, 16 do
        s[i] = s[i] ~ rk[i]
    end
end

local function encrypt_block(block, rk)
    local s = {}
    for i = 1, 16 do
        s[i] = block[i]
    end

    add_round_key(s, rk[1])
    for r = 2, 14 do
        sub_bytes(s)
        shift_rows(s)
        mix_columns(s)
        add_round_key(s, rk[r])
    end
    sub_bytes(s)
    shift_rows(s)
    add_round_key(s, rk[15])

    return s
end

local function decrypt_block(block, rk)
    local s = {}
    for i = 1, 16 do
        s[i] = block[i]
    end

    add_round_key(s, rk[15])
    for r = 14, 2, -1 do
        inv_shift_rows(s)
        inv_sub_bytes(s)
        add_round_key(s, rk[r])
        inv_mix_columns(s)
    end
    inv_shift_rows(s)
    inv_sub_bytes(s)
    add_round_key(s, rk[1])

    return s
end

local function xor_bytes(a, b)
    local out = {}
    for i = 1, #a do
        out[i] = a[i] ~ b[i]
    end
    return out
end

local function pad(data)
    local padlen = 16 - (#data % 16)
    local out = {}
    for i = 1, #data do
        out[i] = data[i]
    end
    for i = #data + 1, #data + padlen do
        out[i] = padlen
    end
    return out
end

local function unpad(data)
    if #data == 0 or #data % 16 ~= 0 then
        return nil
    end
    local padlen = data[#data]
    if padlen < 1 or padlen > 16 then
        return nil
    end
    for i = #data - padlen + 1, #data do
        if data[i] ~= padlen then
            return nil
        end
    end
    local out = {}
    for i = 1, #data - padlen do
        out[i] = data[i]
    end
    return out
end

function M.encrypt(key, iv, plaintext)
    assert(#key == 32)
    assert(#iv == 16)

    local rk = key_expand(key)
    local padded = pad(plaintext)
    local out = {}
    local prev = iv

    for b = 0, (#padded // 16) - 1 do
        local block = {}
        for i = 1, 16 do
            block[i] = padded[b*16 + i]
        end
        block = xor_bytes(block, prev)
        local enc = encrypt_block(block, rk)
        for i = 1, 16 do
            out[#out + 1] = enc[i]
        end
        prev = enc
    end

    return out
end

function M.decrypt(key, iv, ciphertext)
    assert(#key == 32)
    assert(#iv == 16)
    assert(#ciphertext % 16 == 0)

    local rk = key_expand(key)
    local out = {}
    local prev = iv

    for b = 0, (#ciphertext // 16) - 1 do
        local block = {}
        for i = 1, 16 do
            block[i] = ciphertext[b*16 + i]
        end
        local dec = decrypt_block(block, rk)
        dec = xor_bytes(dec, prev)
        for i = 1, 16 do
            out[#out + 1] = dec[i]
        end
        prev = block
    end

    return unpad(out)
end

function M.str_to_bytes(s)
    local out = {}
    for i = 1, #s do
        out[i] = s:byte(i)
    end
    return out
end

function M.bytes_to_str(b)
    local parts = {}
    for i = 1, #b do
        parts[i] = string.char(b[i])
    end
    return table.concat(parts)
end

function M.to_hex(b)
    local hex = "0123456789abcdef"
    local out = {}
    for i = 1, #b do
        local v = b[i]
        out[#out + 1] = hex:sub((v >> 4) + 1, (v >> 4) + 1)
        out[#out + 1] = hex:sub((v & 0xf) + 1, (v & 0xf) + 1)
    end
    return table.concat(out)
end

function M.from_hex(s)
    assert(#s % 2 == 0)
    local out = {}
    for i = 1, #s, 2 do
        out[#out + 1] = tonumber(s:sub(i, i + 1), 16)
    end
    return out
end

-- quick n dirty test runner. run this file straight (lua5.4 aes.lua) and it
-- checks itself. require it as a module and none of this fires.
if not pcall(debug.getlocal, 4, 1) then
    local ok, fail = 0, 0

    local function check(name, cond)
        if cond then
            ok = ok + 1
            print("  ok   " .. name)
        else
            fail = fail + 1
            print("  FAIL " .. name)
        end
    end

    local function same(a, b)
        if #a ~= #b then
            return false
        end
        for i = 1, #a do
            if a[i] ~= b[i] then
                return false
            end
        end
        return true
    end

    print("aes-256-cbc tests")

    -- the one test that actually matters: does it match the official NIST vector.
    -- everything else can pass while you're still subtly wrong, this can't
    do
        local key = M.from_hex("603deb1015ca71be2b73aef0857d77811f352c073b6108d72d9810a30914dff4")
        local iv  = M.from_hex("000102030405060708090a0b0c0d0e0f")
        local ct  = M.encrypt(key, iv, M.from_hex("6bc1bee22e409f96e93d7e117393172a"))
        local blk = {}
        for i = 1, 16 do
            blk[i] = ct[i]
        end
        check("nist sp 800-38a vector", M.to_hex(blk) == "f58c4c04d6e5f1ba779eabfb5f7bfbd6")
    end

    -- the boring sanity check, encrypt then decrypt better give it back
    do
        local key = M.from_hex(("0b"):rep(32))
        local iv  = M.from_hex(("0c"):rep(16))
        local msg = "the quick brown fox etc etc 12345"
        local dec = M.decrypt(key, iv, M.encrypt(key, iv, M.str_to_bytes(msg)))
        check("roundtrip", dec and M.bytes_to_str(dec) == msg)
    end

    -- empty input still has to produce a full pad block, pkcs7 doesnt skip
    do
        local key = M.from_hex(("00"):rep(32))
        local iv  = M.from_hex(("00"):rep(16))
        local ct  = M.encrypt(key, iv, {})
        local dec = M.decrypt(key, iv, ct)
        check("empty -> one block", #ct == 16)
        check("empty roundtrip", dec and #dec == 0)
    end

    -- exactly one block, pkcs7 is forced to tack on a whole extra block. classic gotcha
    do
        local key = M.from_hex(("ab"):rep(32))
        local iv  = M.from_hex(("cd"):rep(16))
        local pt  = {}
        for i = 1, 16 do
            pt[i] = i
        end
        local ct = M.encrypt(key, iv, pt)
        check("16 bytes -> 32 bytes ct", #ct == 32)
        check("16 bytes roundtrip", same(M.decrypt(key, iv, ct), pt))
    end

    -- chain a bunch of blocks, makes sure cbc is actually carrying the prev block
    do
        local key = M.from_hex(("11"):rep(32))
        local iv  = M.from_hex(("22"):rep(16))
        local pt  = {}
        for i = 1, 100 do
            pt[i] = (i * 7) % 256
        end
        check("100 bytes roundtrip", same(M.decrypt(key, iv, M.encrypt(key, iv, pt)), pt))
    end

    -- same plaintext, different iv, better not match or whats the point of an iv
    do
        local key = M.from_hex(("33"):rep(32))
        local pt  = M.str_to_bytes("identical plaintext")
        local c1  = M.encrypt(key, M.from_hex(("00"):rep(16)), pt)
        local c2  = M.encrypt(key, M.from_hex("01" .. ("00"):rep(15)), pt)
        check("different iv -> different ct", not same(c1, c2))
    end

    -- the little helpers, dont want a typo in to_hex ruining your day at 3am
    do
        check("str roundtrip", M.bytes_to_str(M.str_to_bytes("AbC_123!")) == "AbC_123!")
        check("hex roundtrip", M.to_hex(M.from_hex("deadbeef00ff")) == "deadbeef00ff")
    end

    -- flip a byte and the pad check should catch it instead of handing back garbage
    do
        local key = M.from_hex(("44"):rep(32))
        local iv  = M.from_hex(("55"):rep(16))
        local ct  = M.encrypt(key, iv, M.str_to_bytes("abc"))
        ct[#ct] = ct[#ct] ~ 0xff
        check("busted padding -> nil", M.decrypt(key, iv, ct) == nil)
    end

    print(("done: %d ok, %d fail"):format(ok, fail))
    os.exit(fail == 0 and 0 or 1)
end

return M
