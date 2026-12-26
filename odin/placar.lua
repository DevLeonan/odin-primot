-- PLACAR: tela de VITORIA quando a nave mata um player e de DERROTA quando um player mata a gente.
if cfg.fxPlacar == nil then cfg.fxPlacar = true end
local EU = player:getName()
local mapa = modules.game_interface.gameMapPanel

-- ---------------------------------------------------------------- numeros da luta deste char (os outros leem no arquivo da nave)
local lutas, apanhei = {}, {} -- nome -> { ini, ult, d }
local function soma(t, nome, v)
  local k = nome:lower()
  local e = t[k]
  if not e or now - e.ult > 30000 then e = { nome = nome, ini = now, ult = now, d = 0 } t[k] = e end
  e.ult, e.d = now, e.d + v
  return e
end
local function runas() local c = Pala.cercoEstado and Pala.cercoEstado() or {} local j = c.j and c.j[#c.j] return j and j.n or 0, c.p or 0 end
onTextMessage(function(_, t)
  local n, v = t:match("^(.-) loses (%d+) %a+ due to your attack")
  if n and not n:lower():find("^an? ") and not Pala.meuChar(n) then
    local novo = not lutas[n:lower()] or now - lutas[n:lower()].ult > 30000
    local e = soma(lutas, n, tonumber(v))
    if novo then e.mw0, e.p0 = runas() end
    return
  end
  local v2, q = t:match("^You lose (%d+) %a+ due to an attack by (.-)%.?$")
  if q and not q:lower():find("^an? ") and not Pala.meuChar(q) then soma(apanhei, q, tonumber(v2)) end
end)
local alvoVisto = {} -- quem nao bate (sem vaga) tambem conta MW
macro(500, function()
  local nome = Pala.focoPk() or nil
  local c = not nome and (Pala.alvoDoLider() or Pala.alvo()) or nil
  if c and c:isPlayer() then nome = c:getName() end
  if not nome then return end
  local k = nome:lower()
  if not lutas[k] or now - lutas[k].ult > 30000 then local e = soma(lutas, nome, 0) e.mw0, e.p0 = runas() end
  lutas[k].ult = now
end)
local function resumo(nome)
  local e = lutas[nome:lower()]
  if not e then return end
  local mw, p = runas()
  return { a = e.nome, d = e.d, m = math.max(0, mw - (e.mw0 or 0)), p = math.max(0, p - (e.p0 or 0)), t = now - e.ini, i = now - e.ult }
end
function Pala.lutaEstado()
  local melhor
  for k, e in pairs(lutas) do if now - e.ult > 60000 then lutas[k] = nil elseif not melhor or e.ult > melhor.ult then melhor = e end end
  return melhor and resumo(melhor.nome) or nil
end

-- ---------------------------------------------------------------- a tela
local L, A = 420, 190
local raiz = setupUI(string.format([[
UIWidget
  anchors.top: parent.top
  anchors.horizontalCenter: parent.horizontalCenter
  width: %d
  height: %d
  phantom: true
  focusable: false
]], L, A), mapa)
raiz:setVisible(false)
local function filho(x, y, w, h, extra)
  return setupUI(string.format([[
UIWidget
  anchors.top: parent.top
  anchors.left: parent.left
  margin-left: %d
  margin-top: %d
  width: %d
  height: %d
  phantom: true
  font: verdana-11px-antialised
%s]], x, y, w, h, extra or ""), raiz)
end
local nome = filho(20, 66, L - 40, 20, "  text-align: center\n  color: #ffffff\n")
nome:setFont("sans-bold-16px")
local linhas = {}
for i = 1, 3 do
  local y = 92 + (i - 1) * 18
  linhas[i] = {
    n = filho(34, y, 112, 14, "  text-align: left\n  color: #e8e8ee\n"),
    f = filho(150, y + 3, 176, 8, "  background-color: #1b1b20\n"),
    b = filho(150, y + 3, 1, 8, "  background-color: #d9a83a\n"),
    v = filho(332, y, 60, 14, "  text-align: right\n  color: #ffffff\n"),
  }
end
local pe = filho(20, 154, L - 40, 14, "  text-align: center\n  color: #b9b9c4\n")
local mostra -- { t, dur, l = { largura final por linha } }
local function curto(n) return n >= 1e6 and string.format("%.1fkk", n / 1e6) or n >= 1e4 and string.format("%.0fk", n / 1e3) or n >= 1e3 and string.format("%.1fk", n / 1e3) or tostring(n) end
local function abrir(tipo, quem, l, rodape)
  if not cfg.fxPlacar then return false end
  raiz:setImageSource(Pala.img .. (tipo == "vitoria" and "vitoria" or "derrota"))
  nome:setText(quem)
  nome:setColor(tipo == "vitoria" and "#ffe9b0" or "#ffc4bb")
  local maior = 1
  for i = 1, 3 do if l[i] then maior = math.max(maior, l[i].v) end end
  mostra = { t = now, dur = 7000, l = {} }
  for i, x in ipairs(linhas) do
    local e = l[i]
    for _, w in pairs(x) do w:setVisible(e ~= nil) end
    if e then
      x.n:setText(e.n)
      x.v:setText(curto(e.v))
      x.b:setBackgroundColor(tipo == "vitoria" and "#d9a83a" or "#c8402f")
      x.b:setWidth(1)
      mostra.l[i] = 176 * e.v / maior
    end
  end
  pe:setText(rodape)
  raiz:setOpacity(0)
  raiz:setVisible(true)
  if tipo == "vitoria" then Pala.explosao() end
  return true
end
Pala.animar(function(t)
  if not mostra then return end
  local i = t - mostra.t
  if i > mostra.dur or Pala.revidando() and not mostra.teste then mostra = nil return raiz:setVisible(false) end
  local entra = math.min(1, i / 350)
  entra = 1 - (1 - entra) * (1 - entra)
  raiz:setMarginTop(math.floor(mapa:getHeight() * 0.18 - 26 * (1 - entra)))
  raiz:setOpacity(i > mostra.dur - 600 and math.max(0, (mostra.dur - i) / 600) or entra)
  for k, larg in pairs(mostra.l) do
    local f = math.max(0, math.min(1, (i - 350 - k * 120) / 700))
    linhas[k].b:setWidth(math.max(1, math.floor(larg * (1 - (1 - f) * (1 - f)))))
  end
end)
-- a tela so aparece quando a briga acabou de vez: sem PZ lock e sem alvo. Ate la fica guardada, mesmo se eu morrer ou o bot recarregar
if type(cfg.placarEspera) ~= "table" then cfg.placarEspera = {} end
local function guardar(tipo, quem, l, rodape)
  table.insert(cfg.placarEspera, { tipo = tipo, quem = quem, l = l, r = rodape, ts = os.time() })
  while #cfg.placarEspera > 3 do table.remove(cfg.placarEspera, 1) end
  saveConfig()
end
local livreDesde
macro(300, function()
  local e = cfg.placarEspera[1]
  if not e then livreDesde = nil return end
  if type(e.l) ~= "table" or os.time() - (e.ts or 0) > 1800 then table.remove(cfg.placarEspera, 1) return end
  if hppercent() <= 0 or hasPzLock() or Pala.revidando() or mostra then livreDesde = nil return end
  livreDesde = livreDesde or now
  if now - livreDesde < 1500 then return end
  table.remove(cfg.placarEspera, 1)
  saveConfig()
  livreDesde = nil
  abrir(e.tipo, e.quem, e.l, e.r)
end)
local function relogio(ms) local s = math.max(1, math.floor(ms / 1000 + 0.5)) return s < 60 and s .. " s" or math.floor(s / 60) .. " min " .. s % 60 .. " s" end
local function top3(l) table.sort(l, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.n < b.n end) return l end

function Pala.placarVitoria(quem)
  if not cfg.fxPlacar then return false end
  schedule(1100, function() -- da tempo de os outros chars publicarem o ultimo golpe
    local l, mw, p, tempo = {}, 0, 0, 0
    local function por(n, r)
      if not r or type(r.a) ~= "string" or r.a:lower() ~= quem:lower() then return end
      table.insert(l, { n = n, v = tonumber(r.d) or 0 })
      mw, p, tempo = mw + (r.m or 0), p + (r.p or 0), math.max(tempo, r.t or 0)
    end
    por(EU, resumo(quem))
    for _, s in ipairs(Pala.naveEstados()) do por(s.nome, s.lt) end
    local lider = Pala.naveMC() and Pala.naveLider()
    if lider then por(lider.nome, lider.lt) end
    guardar("vitoria", quem, top3(l), "Luta de " .. relogio(tempo) .. "    MW " .. mw .. "    Paralyze " .. p)
  end)
  return true
end
local function mostrarDerrota(d, ja) return (ja and abrir or guardar)("derrota", "por " .. d.quem, d.l, "Aguentei " .. relogio(d.tempo) .. "    Tirei " .. curto(d.tirei) .. " dele") end
local contar = Pala.contarMorte
Pala.contarMorte = function(pk, ...)
  if pk then
    local l, ini = {}, now
    for _, e in pairs(apanhei) do if now - e.ult < 40000 then table.insert(l, { n = e.nome, v = e.d }) ini = math.min(ini, e.ini) end end
    local meu = lutas[pk:lower()]
    local d = { quem = pk, l = top3(l), tempo = now - ini, tirei = meu and meu.d or 0, ts = os.time() }
    while #d.l > 3 do table.remove(d.l) end
    if cfg.fxPlacar then mostrarDerrota(d) end
  end
  apanhei = {}
  return contar(pk, ...)
end
cfg.derrota = nil -- versoes antigas
function Pala.placarTeste(tipo)
  if tipo == "derrota" then return mostrarDerrota({ quem = "Fulano de Tal", l = { { n = "Fulano de Tal", v = 18450 }, { n = "Beltrano", v = 7300 } }, tempo = 23000, tirei = 9100 }, true) end
  return abrir("vitoria", "Fulano de Tal", { { n = "Knight", v = 24300 }, { n = "Druid", v = 11800 }, { n = "Sorcerer", v = 9450 } }, "Luta de 41 s    MW 14    Paralyze 6")
end
