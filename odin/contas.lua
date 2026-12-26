-- ACERTO DE CONTAS: quem nos matou e quem matamos hoje, de todos os seus chars juntos. Zera sozinho na virada do dia.
-- Cada client escreve so o proprio arquivo (nave/pvp_<char>.json) e le o de todos.
Pala.usarAba("PVP")
for k, v in pairs({ contaAviso = true, contaVingar = false }) do if cfg[k] == nil then cfg[k] = v end end
local D = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave"
local EU = player:getName()
local MEU = D .. "/pvp_" .. EU:gsub("[^%w]", "_") .. ".json"
local function hoje() return os.date("%d/%m") end
local function lerArq(f)
  local ok, t = pcall(function() return g_resources.fileExists(f) and json.decode(g_resources.readFileContents(f)) end)
  return ok and type(t) == "table" and t.dia == hoje() and type(t.l) == "table" and t or nil
end

local meu = lerArq(MEU)
local function gravar() pcall(function() g_resources.writeFileContents(MEU, json.encode(meu)) end) end
if not meu then -- primeira vez hoje: aproveita o que ja estava anotado
  meu = { dia = hoje(), l = {} }
  for _, x in ipairs({ { "mortes.txt", "morto por player: (.-) em %d", "eles" }, { "abates.txt", "abati (.+)$", "nos" } }) do
    local ok, txt = pcall(function() local f = OdinPasta .. "/" .. x[1] return g_resources.fileExists(f) and g_resources.readFileContents(f) or "" end)
    for linha in tostring(ok and txt or ""):gmatch("[^\r\n]+") do
      local dia, h, m = linha:match("^(%d%d/%d%d) (%d%d):(%d%d)")
      local nome = linha:match(x[2])
      if dia == hoje() and nome and not Pala.meuChar(nome) then table.insert(meu.l, { tipo = x[3], nome = nome, h = h .. ":" .. m, min = tonumber(h) * 60 + tonumber(m) }) end
    end
  end
  gravar()
end

-- level de quem apareceu num look (o ODIN olha os players sozinho)
local niveis = {}
onTextMessage(function(_, t)
  local nome, l = t:match("^You see (.-) %(Level (%d+)%)")
  if nome then niveis[nome] = tonumber(l) end
end)
local function anotar(tipo, nome)
  if not nome or Pala.meuChar(nome) then return end
  if meu.dia ~= hoje() then meu = { dia = hoje(), l = {} } end
  table.insert(meu.l, { tipo = tipo, nome = nome, h = os.date("%H:%M"), min = tonumber(os.date("%H")) * 60 + tonumber(os.date("%M")), lvl = niveis[nome] })
  while #meu.l > 60 do table.remove(meu.l, 1) end
  gravar()
end
local contar, abater = Pala.contarMorte, Pala.abateu
Pala.contarMorte = function(pk, ...) anotar("eles", pk) return contar(pk, ...) end
Pala.abateu = function(c, ...)
  local antes = cfg.abates
  local r = abater(c, ...)
  if cfg.abates ~= antes then anotar("nos", c:getName()) end
  return r
end

-- ---------------------------------------------------------------- lista
local devem = {} -- nome (minusculo) -> quem nos matou hoje e ainda nao pagou
local function juntar()
  local eles, nos, brutos = {}, {}, {}
  for _, f in ipairs(g_resources.listDirectoryFiles(D, false, false)) do
    if f:find("^pvp_.+%.json$") then
      local t = D .. "/" .. f == MEU and meu or lerArq(D .. "/" .. f)
      if t and t.dia == hoje() then for _, x in ipairs(t.l) do table.insert(brutos, x) end end
    end
  end
  table.sort(brutos, function(a, b) return (a.min or 0) < (b.min or 0) end)
  devem = {}
  for _, x in ipairs(brutos) do
    local l = x.tipo == "eles" and eles or nos
    local e = l[x.nome]
    -- a nave toda conta o mesmo abate: dentro de 1 minuto e o mesmo
    if not e then l[x.nome] = { nome = x.nome, n = 1, h = x.h, min = x.min, lvl = x.lvl }
    else
      if x.tipo == "eles" or (x.min or 0) - (e.min or 0) > 1 then e.n = e.n + 1 end
      e.h, e.min, e.lvl = x.h, x.min, x.lvl or e.lvl
    end
    if x.tipo == "eles" then devem[x.nome:lower()] = x.nome else devem[x.nome:lower()] = nil end
  end
  local function emLista(m) local r = {} for _, e in pairs(m) do table.insert(r, e) end table.sort(r, function(a, b) return a.min > b.min end) return r end
  return emLista(eles), emLista(nos)
end

Pala.titulo("Acerto de contas (hoje)", true)
local tEles = Pala.texto("", "#ff9a8a")
local tNos = Pala.texto("", "#8fe39a")
Pala.switch("contaAviso", "Avisar se aparecer", "Quem nos matou hoje apareceu na tela: aviso e som")
Pala.switch("contaVingar", "Atacar sozinho", "Quem nos matou hoje apareceu COM CAVEIRA: a nave ataca primeiro. Sem caveira ela nunca ataca, para nao pegar red")
local function mostrar(w, titulo, l)
  local r = { titulo .. " (" .. #l .. ")" }
  for i = 1, math.min(#l, 3) do
    local e = l[i]
    table.insert(r, e.nome .. (e.lvl and " " .. e.lvl or "") .. (e.n > 1 and "  x" .. e.n or "") .. "  " .. tostring(e.h) .. (titulo:find("NOS MATARAM") and not devem[e.nome:lower()] and "  pago" or ""))
  end
  if #l == 0 then table.insert(r, "ninguem") end
  local t = table.concat(r, "\n")
  if w:getText() ~= t then w:setText(t) w:setHeight(16 * #r) end
end
local avisei = {}
macro(3000, function()
  local eles, nos = juntar()
  mostrar(tEles, "NOS MATARAM", eles)
  mostrar(tNos, "MATAMOS", nos)
end)
function Pala.deveConta(nome) return type(nome) == "string" and devem[nome:lower()] ~= nil end
macro(500, function()
  if not cfg.contaAviso or isInPz() then return end
  for _, c in ipairs(getSpectators(false)) do
    if c:isPlayer() and not c:isLocalPlayer() and Pala.deveConta(c:getName()) and not Pala.ignorado(c:getName()) and now - (avisei[c:getName()] or -1e9) > 120000 then
      avisei[c:getName()] = now
      Pala.aviso(c:getName() .. " nos matou hoje e esta aqui" .. (Pala.comCaveira(c) and ", COM CAVEIRA!" or "."), "perigo")
      playSound("/sounds/Player_Attack.ogg")
    end
  end
end)
