-- ALIADOS E AMIGOS: duas listas de nicks, as mesmas para todos os seus chars (arquivo nave/amigos.json).
--  * aliados: ninguem seu bate, persegue, joga MW ou area neles. Nao vence nunca: so sai quando voce tira
--  * amigos: o mesmo, e ainda recebem party e jogam junto (amigos.lua)
local ARQ = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/amigos.json"
local L, texto, lidoEm = { amigos = {}, aliados = {}, manda = "eu" }, nil, -1e9
local function ler(ja)
  if not ja and now - lidoEm < 600 then return L end
  lidoEm = now
  local ok, s = pcall(function() return g_resources.fileExists(ARQ) and g_resources.readFileContents(ARQ) end)
  if not ok or not s or s == texto then return L end
  local bom, t = pcall(json.decode, s)
  if bom and type(t) == "table" then -- pegou no meio da escrita: fica com o que ja sabia
    texto = s
    L = { amigos = type(t.amigos) == "table" and t.amigos or {}, aliados = type(t.aliados) == "table" and t.aliados or {}, manda = type(t.manda) == "string" and t.manda or "eu" }
  end
  return L
end
local function gravar()
  lidoEm = now
  pcall(function() texto = json.encode(L) g_resources.writeFileContents(ARQ, texto) end)
end
local function limpo(nome) return (tostring(nome or ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")) end

function Pala.listaDe(qual) -- nomes em ordem
  local l = {}
  for _, n in pairs(ler()[qual]) do table.insert(l, n) end
  table.sort(l, function(a, b) return a:lower() < b:lower() end)
  return l
end
function Pala.ehAmigo(nome) return type(nome) == "string" and ler().amigos[nome:lower()] ~= nil end
function Pala.protegido(nome)
  if type(nome) ~= "string" then return false end
  local k = nome:lower()
  return ler().aliados[k] ~= nil or L.amigos[k] ~= nil or Pala.redeTem(nome)
end
function Pala.quemManda() local m = ler().manda return m ~= "eu" and L.amigos[m] or nil end -- nil: eu
function Pala.porQuemManda(nome) ler(true).manda = nome and L.amigos[nome:lower()] and nome:lower() or "eu" gravar() end
function Pala.mudarQuemManda()
  local l = Pala.listaDe("amigos")
  local atual, i = L.manda, 0
  for k, n in ipairs(l) do if n:lower() == atual then i = k end end
  ler(true).manda = l[i + 1] and l[i + 1]:lower() or "eu"
  gravar()
  return Pala.quemManda()
end
function Pala.porNaLista(qual, nome)
  nome = limpo(nome)
  if #nome < 2 or #nome > 30 or not nome:find("^%a[%a%s'%-%.]*$") then Pala.aviso("Escreva o nick do player.") return false end
  if Pala.meuChar(nome) then Pala.aviso("Esse char e seu.") return false end
  ler(true)[qual][nome:lower()] = nome
  gravar()
  local inimigos = storage.playerList and storage.playerList.enemyList or {}
  for i = #inimigos, 1, -1 do if tostring(inimigos[i]):lower() == nome:lower() then table.remove(inimigos, i) end end
  Pala.aviso(qual == "amigos" and nome .. " agora e AMIGO: recebe party sozinho." or nome .. " agora e ALIADO: ninguem seu bate nele.", "ok")
  return true
end
function Pala.tirarDaLista(qual, nome)
  local t = ler(true)
  local n = t[qual][nome:lower()]
  if not n then return end
  t[qual][nome:lower()] = nil
  if qual == "amigos" and t.manda == nome:lower() then t.manda = "eu" end
  gravar()
  Pala.aviso(n .. " saiu dos " .. qual .. ".")
end

-- nunca: nem clicando nele sem querer
local avisei = -1e9
macro(50, function()
  local t = g_game.getAttackingCreature()
  if not t or not t:isPlayer() or not Pala.protegido(t:getName()) then return end
  g_game.cancelAttack()
  if now - avisei > 3000 then avisei = now Pala.aviso(t:getName() .. " e seu " .. (Pala.ehAmigo(t:getName()) and "AMIGO" or "ALIADO") .. ". Ataque cancelado.", "ok") end
end)

-- linha de nick com situacao e X
function Pala.linhaNick(tirar)
  local w = setupUI([[
UIWidget
  height: 32
  margin-top: 1
  background-color: #18181d

  UIWidget
    id: cor
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: 3
    background-color: #3a3a42
    phantom: true

  UIWidget
    id: nome
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    margin-left: 9
    margin-right: 26
    margin-top: 2
    height: 14
    font: verdana-11px-antialised
    text-align: left
    color: #ffffff
    phantom: true

  UIWidget
    id: info
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: nome.bottom
    margin-left: 9
    margin-right: 26
    height: 14
    font: verdana-11px-antialised
    text-align: left
    color: #8f8f99
    phantom: true

  TyrMini
    id: x
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    margin-right: 4
    width: 20
    height: 20
]])
  w.x:setText("X")
  w.x:setTooltip("Tirar da lista")
  local l = { w = w }
  w.x.onClick = function() if l.quem then tirar(l.quem) end return true end
  function l.por(nome, info, cor)
    if (nome ~= nil) ~= l.ligada then l.ligada = nome ~= nil w:setVisible(l.ligada) end
    l.quem = nome
    if not nome then return end
    if w.nome:getText() ~= nome then w.nome:setText(nome) end
    if w.info:getText() ~= info then w.info:setText(info) w.info:setColor(cor) w.cor:setBackgroundColor(cor) end
  end
  return l
end

Pala.usarAba("PVP")
Pala.titulo("Aliados", true)
local rotulo = Pala.texto("Aliado: nunca atacar", "#8fe39a")
local digitado = ""
local campo = UI.TextEdit("", function(_, t) digitado = t end)
campo:setTooltip("Nick do player que ninguem seu pode atacar")
Pala.botao("NUNCA ATACAR ESTE NICK", function() if Pala.porNaLista("aliados", digitado) then campo:setText("") end end)
  :setTooltip("Vale para todos os seus chars e nao vence. Para tirar, clique no X")
local MAXAL, linhas = 8, {}
for i = 1, MAXAL do linhas[i] = Pala.linhaNick(function(n) Pala.tirarDaLista("aliados", n) end) end
macro(500, function()
  local l = Pala.listaDe("aliados")
  for i, x in ipairs(linhas) do x.por(l[i], "nunca atacar", "#8fe39a") end
  local t = #l > MAXAL and "Aliados: " .. #l .. " (mostro " .. MAXAL .. ")" or "Aliado: nunca atacar"
  if rotulo:getText() ~= t then rotulo:setText(t) end
end).palaTrava = true
