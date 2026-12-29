-- MEMORIA (29/12): o client foi enchendo ate travar porque os carregamentos antigos do bot nunca eram soltos.
-- Pala.raioX() procura quem ainda segura um carregamento antigo e escreve o caminho em chars/<Char>/raiox.txt
local raiz = modules.corelib
local EU = raiz.getfenv(1)
function Pala.raioX(limite)
  local dbg = raiz.debug
  local arq = OdinPasta .. "/raiox.txt"
  if not dbg or not dbg.getregistry then g_resources.writeFileContents(arq, "este client nao tem debug.getregistry") return end
  local t0 = raiz.g_clock.realMillis and raiz.g_clock.realMillis() or os.clock() * 1000
  raiz.collectgarbage() raiz.collectgarbage()
  local mb = math.floor(raiz.collectgarbage("count") / 1024)
  local reg = dbg.getregistry()
  local visto, de, rotulo = { [reg] = true }, {}, {}
  local fila, ini, fim = { reg }, 1, 1
  local velhos, nVelhos, achados = {}, 0, {}
  local get, prox, bruto = dbg.getmetatable or raiz.getmetatable, raiz.next or pairs({}), raiz.rawget
  local function velho(x) return x ~= EU and type(bruto(x, "Pala")) == "table" and type(bruto(x, "OdinVersao")) == "string" end
  local function caminho(x)
    local p, n = {}, 0
    while x and rotulo[x] and n < 9 do
      local s = rotulo[x]
      if type(x) == "table" and de[x] == reg then -- a tabela de campos de um widget: o nome dos campos diz qual e
        local ks = {}
        for k in prox, x do if type(k) == "string" then ks[#ks + 1] = k if #ks >= 9 then break end end end
        s = s .. "{" .. table.concat(ks, ",") .. "}"
      end
      table.insert(p, 1, s)
      x, n = de[x], n + 1
    end
    return table.concat(p, " > ")
  end
  local function ver(x, pai, nome)
    local t = type(x)
    if t ~= "table" and t ~= "function" and t ~= "userdata" then return end
    if x == EU then return end
    if t == "table" and velho(x) then
      if not velhos[x] then nVelhos = nVelhos + 1 velhos[x] = nVelhos end
      if #achados < (limite or 150) then achados[#achados + 1] = "#" .. velhos[x] .. "  " .. caminho(pai) .. " > " .. nome end
      return
    end
    if visto[x] then return end
    visto[x] = true
    de[x], rotulo[x] = pai, nome
    fim = fim + 1
    fila[fim] = x
  end
  local n = 0
  while ini <= fim and n < 1500000 do
    local x = fila[ini]
    fila[ini] = nil
    ini, n = ini + 1, n + 1
    local t = type(x)
    if t == "table" then
      local mt = get(x)
      if mt then ver(mt, x, "<mt>") end
      local fraco = mt and type(bruto(mt, "__mode")) == "string" and bruto(mt, "__mode") or ""
      for k, v in prox, x do
        if not fraco:find("k") then ver(k, x, "<chave>") end
        if not fraco:find("v") then ver(v, x, type(k) == "string" and k:sub(1, 40) or "[" .. type(k) .. (type(k) == "number" and " " .. k or "") .. "]") end
      end
    elseif t == "function" then
      local info = dbg.getinfo(x, "S")
      local onde = info and (tostring(info.source):sub(-34) .. ":" .. tostring(info.linedefined)) or "?"
      ver(dbg.getfenv(x), x, "<env " .. onde .. ">")
      for i = 1, 250 do
        local nome, v = dbg.getupvalue(x, i)
        if not nome then break end
        ver(v, x, "^" .. nome .. " (" .. onde .. ")")
      end
    else
      local mt = get(x)
      if mt then ver(mt, x, "<mt>") end
      ver(dbg.getfenv(x), x, "<env>")
    end
  end
  local t1 = raiz.g_clock.realMillis and raiz.g_clock.realMillis() or os.clock() * 1000
  local ops = 0
  if raiz.HTTP and raiz.HTTP.operations then for _ in pairs(raiz.HTTP.operations) do ops = ops + 1 end end
  g_resources.writeFileContents(arq, os.date("%d/%m %H:%M:%S") .. "  " .. mb .. " MB vivos, " .. nVelhos .. " carregamentos antigos presos, " .. ops .. " consultas guardadas, " .. n .. " objetos, " .. math.floor(t1 - t0) .. " ms\n" .. table.concat(achados, "\n") .. "\n")
  return nVelhos, mb
end
