-- Private fallback only. Never publish a partial library to other addons.
local _, EC = ...
local stub = {libs={}}
EC.PrivateStub = stub
function stub:NewLibrary(key)
    self.libs[key] = {}
    return self.libs[key]
end
function stub:GetLibrary(key) return self.libs[key] end
setmetatable(stub,{__call=stub.GetLibrary})
