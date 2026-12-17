-- CrossPoint follows the URL in "u" server-side, including private addresses.
-- Accept only its own link format for the local read-only OPDShelf catalog.
local root = "http%3A%2F%2Fopdshelf%3A3000%2F"

local function catalog_path(path)
  local id, query = path:match("^(/opds/%d+)(.*)$")
  if not id then return path end
  -- Even the first page must use the fixed origin, regardless of the source
  -- URL saved on the account. CrossPoint still checks ownership and Basic auth.
  if query == "" then return id .. "?u=" .. root end

  -- Search substitution belongs only in the OPDShelf search query.
  local search = query:match("^%?q=[^&]*&u=([^&]+)$")
  if search then
    if search == root .. "opds%2Fsearch%3Fq%3D%7BsearchTerms%7D" then return path end
    return nil
  end
  local target = query:match("^%?u=([^&]+)$")
  if not target or target:sub(1, #root) ~= root then return nil end
  local function decode(s)
    return (s:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end))
  end
  local resource = decode(target:sub(#root + 1)):match("^[^?]*")
  resource = decode(resource)
  if resource:find("[%c\\]") or ("/" .. resource .. "/"):find("/%.%./") then return nil end
  if resource == "" or resource:match("^opds/") or resource:match("^download/")
    or resource:match("^cover/") or resource:match("^thumb/") then
    return path
  end
end

function envoy_on_request(handle)
  local headers = handle:headers()
  local path = headers:get(":path")
  local allowed = catalog_path(path)
  if not allowed then
    handle:respond({[":status"] = "404"}, "")
  elseif allowed ~= path then
    headers:replace(":path", allowed)
  end
end
