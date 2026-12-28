-- RELATORIO: exp, gold, kills, ranking das caves e protecao de itens
if type(cfg.caves) ~= "table" then cfg.caves = {} end
local s
local function zerar()
  s = { t = now, kills = 0, por = {}, mortes = 0, pks = 0, exp = 0, gold = 0, level = lvl(), raros = {} }
  Pala.kills, Pala.goldHora, Pala.grafico = 0, "--", {}
end
zerar()
function Pala.goldSessao() return s.gold end
function Pala.expSessao() return s.exp end -- o client trava a Experience em 2.147.483.647

Pala.usarAba("Util")
Pala.titulo("Relatorio", true)
local resumo = Pala.texto("", "#d8d8de")
Pala.botao("Zerar sessao", zerar)
Pala.titulo("Melhores caves")
local ranking = Pala.texto("", "#d8d8de")
Pala.botao("Zerar ranking", function() cfg.caves = {} end)

Pala.titulo("Nunca vender", true)
Pala.texto("Arraste os itens protegidos")
Pala.listaItens("protegidos")
Pala.texto("Ou escreva os nomes, com virgula")
UI.TextEdit(cfg.raros, function(_, text) cfg.raros = text end)
local trava = Pala.botao("", function()
  cfg.vendaTravada = false
  Pala.aviso("Venda liberada de novo.", "ok")
end)

-- ---------------------------------------------------------------- arquivos
local function arquivo(nome, linha)
  local f = OdinPasta .. "/" .. nome
  local antigo = g_resources.fileExists(f) and g_resources.readFileContents(f) or ""
  if #antigo > 60000 then antigo = antigo:sub(-30000) end
  g_resources.writeFileContents(f, antigo .. os.date("%d/%m %H:%M:%S") .. "  " .. linha .. "\n")
end
Pala.arquivo = arquivo

function Pala.contarMorte(pk)
  s.mortes = s.mortes + 1
  if pk then s.pks = s.pks + 1 end
  arquivo("mortes.txt", "Level " .. lvl() .. (pk and (" - morto por player: " .. pk) or " - morto na hunt") .. " em " .. posx() .. "," .. posy() .. "," .. posz())
end

-- ---------------------------------------------------------------- itens protegidos
local function travar(motivo)
  if cfg.vendaTravada then return end
  cfg.vendaTravada = true -- na mesma hora: o proximo !sellall venderia o item
  table.insert(s.raros, motivo)
  playSound("/sounds/magnum.ogg")
  g_window.flash()
  Pala.conquista("DROP: " .. motivo:upper())
  Pala.aviso("Venda travada para nao perder: " .. motivo, "perigo")
end

-- chamada antes de cada !sellall. Nao depende de mensagem: olha o que esta nas backpacks abertas
-- Com BP fechada o item protegido nao aparece e seria vendido: antes de vender abre todas, e as que abriu ficam abertas
local olhar, limpoEm = false, -1e9
local function protegidoNela(c) for _, x in ipairs(c:getItems()) do if table.contains(cfg.protegidos, x:getId()) then return true end end end
macro(300, function()
  if not olhar then return end
  if Pala.emPvp or Pala.revidando() or Pala.bpsOcupado("protegido") then return end
  local r = Pala.bpsBusca("protegido", protegidoNela, { manter = 14 })
  if r == "procurando" then return end
  olhar = false
  if r == "nao tem" then limpoEm = now end
  Pala.bpsFim("protegido")
end)
function Pala.temProtegido()
  for _, id in ipairs(cfg.protegidos) do
    for _, container in pairs(getContainers()) do
      for _, item in ipairs(container:getItems()) do
        if item:getId() == id then
          travar("item protegido")
          return true
        end
      end
    end
  end
  if #cfg.protegidos > 0 and now - limpoEm > 60000 and not Pala.bpsTudoAberto() then olhar = true return true end
  return false
end

local function nomeRaro(loot)
  for nome in cfg.raros:gmatch("[^,]+") do
    nome = nome:lower():gsub("^%s+", ""):gsub("%s+$", "")
    if #nome >= 3 and loot:find(nome, 1, true) then return nome end
  end
end

-- ---------------------------------------------------------------- mensagens do servidor
local MOEDAS = { { "(%d+)x? gold coin", 1 }, { "(%d+)x? platinum coin", 100 }, { "(%d+)x? crystal coin", 10000 } }
local ultimoLoot = ""
local function numero(t) -- "1.234.567" ou "1,234,567"
  return tonumber((t:gsub("[%.,]", ""))) or 0
end

local function servidor(text)
  local t = text:lower()

  -- "You sold all items, gain 230000 gold by sell loots!"
  local venda = t:match("gain ([%d%.,]+) gold by sell") or t:match("sold.-gain ([%d%.,]+) gold")
  if venda then
    s.gold = s.gold + numero(venda)
    return
  end

  local bicho, feito, total = t:match("task %((.-)%): (%d+) ?/ ?(%d+)")
  if bicho then Pala.task = { nome = bicho, feito = tonumber(feito), total = tonumber(total) } return end
  if t:find("was not justified") then
    local hoje = os.date("%d/%m")
    if cfg.fragsDia ~= hoje then cfg.fragsDia, cfg.frags = hoje, 0 end
    cfg.frags = cfg.frags + 1
    return
  end

  if not t:find("loot") then return end
  if t == ultimoLoot and now - (Pala.lootEm or 0) < 50 then return end -- a mesma mensagem por dois caminhos
  ultimoLoot, Pala.lootEm = t, now
  for _, m in ipairs(MOEDAS) do
    for n in t:gmatch(m[1]) do s.gold = s.gold + tonumber(n) * m[2] end
  end
  local raro = nomeRaro(t)
  if raro then
    arquivo("drops.txt", raro .. "  (" .. text .. ")")
    travar(raro)
  end
end
onTextMessage(function(_, text) servidor(text) end)
-- o Primot manda o loot pelo canal Loot, que chega como conversa sem autor
onTalk(function(name, _, _, text, channelId)
  if name ~= player:getName() and (name == "" or not getPlayerByName(name)) and (channelId or 0) > 0 then servidor(text) end
end)

-- kills: conta o monstro que morreu perto de voce
local mortos = {}
onCreatureHealthPercentChange(function(c, hpp)
  if hpp > 0 or mortos[c:getId()] then return end
  if c:isPlayer() then mortos[c:getId()] = now if Pala.abateu then Pala.abateu(c) end return end
  if not c:isMonster() then return end
  local p = c:getPosition()
  if not p or p.z ~= posz() or getDistanceBetween(pos(), p) > 7 then return end
  mortos[c:getId()] = now
  local nome = c:getName():lower()
  s.kills = s.kills + 1
  s.por[nome] = (s.por[nome] or 0) + 1
  Pala.kills, Pala.killsPor = s.kills, s.por
  if Pala.andarMatou then Pala.andarMatou(p.z) end
end)
-- BICHOS POR ANDAR: em hunt de varios andares, mostra em chars/<Char>/andares.txt quanto cada andar rende. Serve para tirar da rota o andar vazio
local and_ = { h = nil, t = now, z = {} }
local function andarDe(z) and_.z[z] = and_.z[z] or { k = 0, s = 0 } return and_.z[z] end
function Pala.andarMatou(z) if CaveBot.isOn() then andarDe(z).k = andarDe(z).k + 1 end end
macro(1000, function()
  local h = CaveBot.isOn() and storage._configs.cavebot_configs.selected or nil
  if h ~= and_.h then if h then and_ = { h = h, t = now, z = {} } end return end
  if not h or isInPz() then return end
  andarDe(posz()).s = andarDe(posz()).s + 1
  if now - and_.t < 600000 then return end
  local l, n = {}, 0
  for z = 0, 15 do local x = and_.z[z] if x and x.s >= 5 then n = n + 1 l[#l + 1] = "andar " .. z .. ": " .. x.k .. " em " .. x.s .. "s (" .. math.floor(x.k / x.s * 3600) .. "/h)" end end
  if n > 1 then arquivo("andares.txt", h .. "  " .. table.concat(l, "   ")) end
  and_ = { h = h, t = now, z = {} }
end)
-- PASSAGEM NOVA: usou alguma coisa (espelho, alavanca) ou pisou num quadrado e apareceu longe. Fica em chars/<Char>/passagens.txt, para eu por na rota
local usei
if onUse then onUse(function(p, id) if p and p.x and p.x < 65535 then usei = { p = p, id = id, t = now } end end) end
onPlayerPositionChange(function(novo, velho)
  if not novo or not velho or hppercent() <= 0 then return end
  local d = math.max(math.abs(novo.x - velho.x), math.abs(novo.y - velho.y))
  if d <= 3 and math.abs(novo.z - velho.z) <= 1 or novo.z == 7 and math.abs(novo.x - 2047) <= 30 and math.abs(novo.y - 2050) <= 30 or velho.z == 7 and math.abs(velho.x - 2047) <= 30 and math.abs(velho.y - 2050) <= 30 then return end
  local u = usei and now - usei.t < 2500 and " usando " .. tostring(usei.id) .. " em " .. usei.p.x .. "," .. usei.p.y .. "," .. usei.p.z or ""
  arquivo("passagens.txt", velho.x .. "," .. velho.y .. "," .. velho.z .. " -> " .. novo.x .. "," .. novo.y .. "," .. novo.z .. u)
end)
macro(30000, function()
  for id, t in pairs(mortos) do if now - t > 30000 then mortos[id] = nil end end
end)

-- ---------------------------------------------------------------- contas
local function curto(n)
  if n >= 1e9 then return string.format("%.2fkkk", n / 1e9) end
  if n >= 1e6 then return string.format("%.1fkk", n / 1e6) end
  if n >= 1e3 then return string.format("%.0fk", n / 1e3) end
  return tostring(math.floor(n))
end
local function tempo(seg)
  return seg >= 3600 and string.format("%dh%02d", math.floor(seg / 3600), math.floor(seg % 3600 / 60)) or math.floor(seg / 60) .. "min"
end

local expAntes, killsAntes, goldAntes, ultimo = Pala.expAtual(), 0, 0, now
macro(5000, function()
  local e, dt = Pala.expAtual(), (now - ultimo) / 1000
  local ganho = math.max(0, e - expAntes) -- morte ou reset nao contam como prejuizo da cave
  if s.kills < killsAntes or s.gold < goldAntes then killsAntes, goldAntes = 0, 0 end -- sessao zerada
  s.exp = s.exp + ganho
  local cave = storage._configs.cavebot_configs.selected
  if cave and CaveBot.isOn() and not isInPz() then
    local c = cfg.caves[cave] or { seg = 0, exp = 0, kills = 0 }
    c.seg, c.exp, c.kills, c.gold = c.seg + dt, c.exp + ganho, c.kills + s.kills - killsAntes, (c.gold or 0) + s.gold - goldAntes
    cfg.caves[cave] = c
  end
  expAntes, killsAntes, goldAntes, ultimo = e, s.kills, s.gold, now

  local seg = math.max(1, (now - s.t) / 1000)
  Pala.goldHora = seg >= 60 and curto(s.gold * 3600 / seg) or "--"
  local top, qtd = "--", 0
  for nome, n in pairs(s.por) do if n > qtd then top, qtd = nome, n end end
  local levels = lvl() - s.level
  local porHora = s.exp * 3600 / seg
  local falta = Pala.expDoLevel(lvl() + 1) - e
  local prox = porHora > 0 and seg >= 60 and falta * 3600 / porHora or nil
  Pala.sessao = {
    tempo = tempo(seg), exp = curto(s.exp), levels = (levels >= 0 and "+" or "") .. levels, gold = curto(s.gold),
    kills = seg >= 60 and curto(s.kills * 3600 / seg) or "--", mortes = s.mortes, cave = cave or "--",
    prox = prox and (prox < 60 and math.floor(prox) .. "s" or prox < 3600 and math.floor(prox / 60) .. "min" or "1h+") or "--",
  }
  -- grafico: exp ganha a cada 30s
  s.balde = (s.balde or 0) + ganho
  if now - (s.baldeT or s.t) >= 30000 then
    table.insert(Pala.grafico, s.balde)
    if #Pala.grafico > 40 then table.remove(Pala.grafico, 1) end
    s.balde, s.baldeT = 0, now
  end
  resumo:setText(table.concat({
    "Tempo: " .. tempo(seg) .. "  (" .. (levels >= 0 and "+" or "") .. levels .. " lvl)",
    "Exp: " .. curto(s.exp) .. "  (" .. curto(s.exp * 3600 / seg) .. "/h)",
    "Gold: " .. curto(s.gold) .. "  (" .. Pala.goldHora .. "/h)",
    "Kills: " .. s.kills .. "  (" .. top .. ")",
    "Mortes: " .. s.mortes .. "  (" .. s.pks .. " por PK)",
  }, "\n"))

  local lista = {}
  for nome, c in pairs(cfg.caves) do
    if c.seg >= 300 then table.insert(lista, { nome = nome, h = c.exp * 3600 / c.seg, g = (c.gold or 0) * 3600 / c.seg, seg = c.seg }) end
  end
  table.sort(lista, function(a, b) return a.h > b.h end)
  local linhas = {}
  for i = 1, math.min(5, #lista) do
    local c = lista[i]
    table.insert(linhas, i .. ". " .. c.nome .. " (" .. tempo(c.seg) .. ")\n" .. curto(c.h) .. " exp/h  " .. curto(c.g) .. " gold/h")
  end
  ranking:setText(#linhas > 0 and table.concat(linhas, "\n") or "Cace 5 min com o\nCaveBot para aparecer")

  trava:setText(cfg.vendaTravada and "TRAVADA: liberar" or "Venda liberada")
  Pala.pintar(trava, cfg.vendaTravada, true)
end)

-- salva de 5 em 5 minutos: se o client cair, nao perde configuracao nem rotas
macro(300000, function() saveConfig() end).palaTrava = true
Pala.secaoEfeitos()
