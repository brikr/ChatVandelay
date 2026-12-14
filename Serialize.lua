local _, ns = ...

-- Export strings: the snapshot table as CBOR, Deflate-compressed, then Base64,
-- all with the client's built-in C_EncodingUtil (no LibDeflate needed).
-- CBOR only carries data, so decoding a pasted string can never run code.

local Serialize = {}
ns.Serialize = Serialize

local PREFIX = "CV1:"

local EncodingUtil = C_EncodingUtil

function Serialize.Encode(value)
  local cbor = EncodingUtil.SerializeCBOR(value)
  local compressed = EncodingUtil.CompressString(cbor, Enum.CompressionMethod.Deflate, Enum.CompressionLevel.OptimizeForSize)
  return PREFIX .. EncodingUtil.EncodeBase64(compressed)
end

-- Returns the decoded value, or nil and an error message.
function Serialize.Decode(text)
  -- Copying through other apps can wrap long lines; Base64 has no whitespace.
  text = (text or ""):gsub("%s", "")
  if text:sub(1, #PREFIX) ~= PREFIX then
    return nil, "not a Chat Vandelay export string"
  end
  local ok, value = pcall(function()
    local compressed = EncodingUtil.DecodeBase64(text:sub(#PREFIX + 1))
    local cbor = EncodingUtil.DecompressString(compressed, Enum.CompressionMethod.Deflate)
    return EncodingUtil.DeserializeCBOR(cbor)
  end)
  if not ok or type(value) ~= "table" then
    return nil, "the string is damaged or incomplete; copy it again"
  end
  return value
end
