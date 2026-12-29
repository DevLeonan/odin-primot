-- PASSOS: um motor so para andar liso (perseguir, ir para a hunt, CaveBot, nave).
-- O travadinho de antes: andar um passo, esperar, calcular, andar outro. Aqui o caminho inteiro vai de uma vez e o proximo e mandado
-- ANTES de o char parar. Como a ordem leva um tempo ate o servidor, o caminho novo parte de onde o servidor JA VAI ESTAR, nao de onde
-- o char aparece na tela: sem isso ele anda um passo torto, bate na parede e para.
local VET = { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 } }
local R = { fila = {}, ult = -1e9, ultDir = 0, enviou = -1e9 } -- fila: passos que o servidor ainda vai dar
local ida = 90 -- ms entre mandar andar e ver o char andar
if type(cfg.custoDiagonal) ~= "number" then cfg.custoDiagonal = 3 end -- quantos passos retos demora uma diagonal neste servidor (medido)
local livreEm, relogio = 0, modules.corelib.g_clock

local function dist(a, b) return a.z == b.z and math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) or 999 end
local function direcao(a, b)
  if a.z ~= b.z then return end
  for d = 0, 7 do if a.x + VET[d][1] == b.x and a.y + VET[d][2] == b.y then return d end end
end
local function mover(p, d) return { x = p.x + VET[d][1], y = p.y + VET[d][2], z = p.z } end
local function dura(d)
  local ok, v = pcall(function() return player:getStepDuration(false, d) end)
  v = ok and tonumber(v) or 150
  return math.max(40, math.min(1500, v))
end
Pala.duraPasso = dura
function Pala.idaVolta() return ida end

local ouvintes = {}
function Pala.aoAndar(f) table.insert(ouvintes, f) end -- a cada passo meu, na hora
local function olhar()
  local p, a = pos(), R.pos
  if a and a.x == p.x and a.y == p.y and a.z == p.z then return p end
  R.pos = { x = p.x, y = p.y, z = p.z }
  if a then
    local d = direcao(a, p)
    if R.partida then
      if R.livre and d and R.fila[1] == d then ida = ida * 0.7 + math.max(30, math.min(300, now - R.partida)) * 0.3 end -- so vale quando o char ja podia andar
      R.partida = nil
    end
    if d and R.fila[1] == d and R.ultDir > 3 and R.seguido then
      local x = (now - R.ult) / dura(0)
      if x > 0.8 and x < 5 then cfg.custoDiagonal = cfg.custoDiagonal * 0.8 + x * 0.2 end
    end
    if d and R.fila[1] == d then table.remove(R.fila, 1) R.seguido, R.meuEm = #R.fila > 0, now else R.seguido = false if #R.fila > 0 then R.solta = { f = R.fila, t = now } end R.fila, R.dest = {}, nil end -- fui empurrado, teleportado, ou andaram por mim
    R.ult, R.ultDir = now, d or 0
  end
  return p
end
onPlayerPositionChange(function(novo, velho)
  if not novo or not velho then return end
  local p = olhar()
  if p.x ~= novo.x or p.y ~= novo.y or p.z ~= novo.z then return end
  for _, f in ipairs(ouvintes) do f(p) end
end)

-- "nao tem espaco": alguem entrou na frente e o servidor parou de andar. Refaz na hora, sem esperar perceber que parou
onTextMessage(function(_, t)
  if #R.fila == 0 or now - R.enviou < 20 then return end
  if not (t:find("not enough room") or t:find("no way") or t:find("not possible")) then return end
  if now - R.ult < dura(R.ultDir) - 40 then return end -- a resposta e de outra coisa (runa, empurrao): ainda estou no meio do passo
  R.solta = { f = R.fila, t = now } -- a recusa pode ser da ordem anterior: esta aqui ainda pode valer
  R.fila, R.dest, R.partida = {}, nil, nil
  local p = olhar()
  for _, f in ipairs(ouvintes) do f(p) end
end)

-- onde o servidor vai estar quando a ordem de agora chegar nele, e quantos passos da fila ja nao da para mudar
local function previsao(p)
  local n, q = 0, p
  local t = R.partida and math.max(0, R.partida + ida - now) or math.max(0, dura(R.ultDir) - (now - R.ult))
  while R.fila[n + 1] and t <= ida + 10 do
    n = n + 1
    q = mover(q, R.fila[n])
    t = t + dura(R.fila[n])
  end
  return q, n, #R.fila > n and math.abs(t - ida) < 25 -- no limite: pode ter dado mais um passo ou nao
end
local function fim(p) local q = p for _, d in ipairs(R.fila) do q = mover(q, d) end return q end
-- mandei andar e ele nao andou: tinha bicho na frente, ou o servidor recusou
local function travou()
  if #R.fila == 0 then return false end
  local devia = math.max(R.ult + dura(R.ultDir), (R.partida or -1e9) + ida)
  return now - devia > ida * 0.5 + 110
end
function Pala.andando() olhar() return #R.fila > 0 and not travou() end
function Pala.passosFaltam() olhar() return travou() and 0 or #R.fila end
function Pala.tempoFalta() -- ms ate o char parar
  if Pala.passosFaltam() == 0 then return 0 end
  local t = R.partida and math.max(0, R.partida + ida - now) or math.max(0, dura(R.ultDir) - (now - R.ult))
  for _, d in ipairs(R.fila) do t = t + dura(d) end
  return t
end
function Pala.passoMeu() return now - (R.meuEm or -1e9) < 30 end -- este passo foi o motor que deu
function Pala.donoDoPasso() return #R.fila > 0 and R.dono or nil end
function Pala.pararPassos()
  if #R.fila == 0 and not player:isWalking() then return end
  if #R.fila > 0 then R.solta = { f = R.fila, t = now } end -- ate o servidor receber o "para" ele ainda anda
  R.fila, R.dest, R.partida = {}, nil, nil
  g_game.stop()
end
function Pala.destinoPasso() return #R.fila > 0 and R.dest or nil end -- para onde estou indo agora
function Pala.fimDoCaminho() return fim(olhar()) end

-- portais: o item e sempre o 1949. Passar por cima de um no meio do caminho leva o char para outro lugar do mapa.
-- Os que ja vi ficam guardados, para valer tambem quando estao fora da tela
local PORTAL = 1949
if type(cfg.portais) ~= "table" then cfg.portais = {} end
local function chave(p) return p.x .. "," .. p.y .. "," .. p.z end
-- APRENDE: neste client o item do portal nem sempre e o 1949 e nenhum era reconhecido. Ex.: demon_1, a saida fica 3 sqm ao lado da chegada e a
-- nave entrava nela sem querer. O quadrado que ja jogou um char para longe (ou para o andar de baixo) 2 vezes vira proibido no meio do caminho.
-- A lista e uma so para todos os chars do PC: nave/portais.json
local BURACO = { ["457,1137,7"] = 9, ["467,1136,7"] = 9, -- demon_1: portal de saida e buraco
  ["1420,464,4"] = 9, ["1443,455,3"] = 9 } -- asura: buraco para uma sala fechada (so sai com exani tera) e buraco para o andar de baixo. No mapa parecem chao comum
local ARQ_POR = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/portais.json"
local sabidos, sabidosEm = {}, -1e9
local function lerSabidos()
  if now - sabidosEm < 20000 then return sabidos end
  sabidosEm = now
  local ok, t = pcall(function() return g_resources.fileExists(ARQ_POR) and json.decode(g_resources.readFileContents(ARQ_POR)) end)
  sabidos = ok and type(t) == "table" and t or {}
  return sabidos
end
-- de = ultimo quadrado antes do pulo (o servidor mostra o char em cima do portal), para = onde caiu
function Pala.aprenderPortal(de, para)
  local longe = math.max(math.abs(de.x - para.x), math.abs(de.y - para.y)) > 20 -- escada comum desloca no maximo 2
  local caiu = para.z == de.z + 1 and de.x == para.x and de.y == para.y
  if not longe and not caiu then return end
  local k = chave(de)
  if BURACO[k] then return end
  sabidosEm = -1e9
  local t = lerSabidos()
  if (tonumber(t[k]) or 0) >= 9 then return end
  t[k] = math.max((tonumber(t[k]) or 0) + 1, caiu and 2 or 0) -- cai reto para o andar de baixo: e buraco, uma vez basta
  pcall(function() g_resources.writeFileContents(ARQ_POR, json.encode(t)) end)
  if t[k] == 2 then Pala.arquivo("piloto.txt", "aprendi: " .. k .. " leva para outro lugar (" .. chave(para) .. "). Nao passo mais por cima") end
end
local function portal(p)
  local k = chave(p)
  if cfg.portais[k] or BURACO[k] or (tonumber(lerSabidos()[k]) or 0) >= 2 then return true end
  local t = g_map.getTile(p)
  for _, i in ipairs(t and t:getItems() or {}) do if i:getId() == PORTAL then cfg.portais[k] = true return true end end
  return false
end
Pala.ehPortal = portal
-- CAI NUM BURACO: se la embaixo e uma sala fechada, volta para baixo do buraco e usa exani tera. Vale para o lider e para os MCs, cada um por si.
-- Antes o MC tentava repetir o caminho do lider e ficava preso na sala
local preso -- { de, em, t, fechado }
local GIRO = { ["0,-1"] = 0, ["1,0"] = 1, ["0,1"] = 2, ["-1,0"] = 3, ["1,-1"] = 4, ["1,1"] = 5, ["-1,1"] = 6, ["-1,-1"] = 7 }
function Pala.ehPrisao(p) return chave(p) == "1420,464,4" end
function Pala.noBuraco() return preso ~= nil and preso.fechado == true end
local function salaFechada(p) -- anda pelo que esta na tela: poucos quadrados, sem escada e sem chegar na borda = nao tem saida
  local fila, visto, i = { p }, { [chave(p)] = true }, 1
  while fila[i] do
    local o = fila[i]
    i = i + 1
    if #fila > 45 or math.abs(o.x - p.x) >= 7 or math.abs(o.y - p.y) >= 5 then return false end
    for x = -1, 1 do for y = -1, 1 do
      local q = { x = o.x + x, y = o.y + y, z = o.z }
      local k = chave(q)
      if not visto[k] then
        visto[k] = true
        if Pala.corEscada(q) or portal(q) then return false end
        local t = g_map.getTile(q)
        if t and t:isWalkable(true) then fila[#fila + 1] = q end
      end
    end end
  end
  return true
end
onPlayerPositionChange(function(novo, velho)
  if not novo or not velho then return end
  if novo.z == velho.z + 1 and novo.x == velho.x and novo.y == velho.y then preso = { de = velho, em = novo, t = now } return end
  if preso and (novo.z ~= preso.em.z or math.max(math.abs(novo.x - preso.em.x), math.abs(novo.y - preso.em.y)) > 9) then preso = nil end
end)
local andei, falei = -1e9, -1e9
macro(200, function()
  if not preso then return end
  if hppercent() <= 0 or now - preso.t > 120000 or #Pala.teclasDeAndar() > 0 then preso = nil return end -- voce pegou na mao: nao briga com voce
  if not CaveBot.isOn() and not Pala.naveMC() and not (Pala.cacaAtiva and Pala.cacaAtiva()) then return end
  if now - preso.t < 500 then return end -- o andar novo ainda esta chegando na tela
  if preso.fechado == nil then
    local k = chave(preso.de)
    local ok, r = pcall(salaFechada, pos())
    preso.fechado = Pala.ehPrisao(preso.de) or k ~= "1443,455,3" and ok and r == true -- a do andar 3 de asura tem porta: sai andando
    if not preso.fechado then preso = nil return end
    Pala.arquivo("piloto.txt", "cai num buraco em " .. chave(preso.de) .. ", sala fechada: volto com exani tera")
  end
  CaveBot.delay(600)
  local p, e = pos(), preso.em
  local dx, dy = e.x - p.x, e.y - p.y
  if dx == 0 and dy == 0 then
    if now - falei >= 1100 then
      preso.n = (preso.n or 0) + 1
      if preso.n > 6 then Pala.arquivo("piloto.txt", "exani tera nao me tirou do buraco: tento sair andando") preso = nil return end -- aqui nao e lugar de corda
      falei = now
      say("exani tera")
    end
    return
  end
  if player:isWalking() or now - andei < 350 then return end
  local t = g_map.getTile(e)
  if t and t:hasCreature() and math.max(math.abs(dx), math.abs(dy)) <= 1 then return end -- outro char esta embaixo do buraco: espera ele subir
  andei = now
  if math.max(math.abs(dx), math.abs(dy)) == 1 then g_game.walk(GIRO[dx .. "," .. dy]) else autoWalk(e, 20, { ignoreNonPathable = true, precision = 1, ignoreCreatures = true }) end
end)
-- ESCADAS: pisar em uma no meio do caminho troca de andar. A volta da werelion passava em cima da escada da entrada, o char subia, ficava
-- parado e ia para o templo. Certeza de escada: as coladas na chegada de cada rota e as que ja me levaram para outro andar
if type(cfg.escadas) ~= "table" then cfg.escadas = {} end
local function amarelo(p) return Pala.corEscada(p) end
local daRota, daRotaEm = {}, -1e9
local function passagem(p)
  local k = chave(p)
  if cfg.escadas[k] then return true end
  if now - daRotaEm > 60000 then
    daRota, daRotaEm = {}, now
    for _, r in pairs(cfg.rotas or {}) do
      for _, s in ipairs(type(r) == "table" and r or {}) do
        if s.t == "salto" and s.nx then
          local l = {}
          for x = -1, 1 do for y = -1, 1 do local q = { x = s.nx + x, y = s.ny + y, z = s.nz } if amarelo(q) then l[#l + 1] = chave(q) end end end
          if #l <= 4 then for _, c in ipairs(l) do daRota[c] = true end end -- mais que isso e chao pintado de amarelo, nao escada
        end
      end
    end
  end
  return daRota[k] == true
end
Pala.ehPassagem = passagem
onPlayerPositionChange(function(novo, velho)
  if not novo or not velho or math.abs(novo.z - velho.z) ~= 1 or math.max(math.abs(novo.x - velho.x), math.abs(novo.y - velho.y)) > 2 then return end
  daRotaEm = -1e9 -- andar novo na tela: agora da para ver as escadas dele
  if amarelo(velho) then cfg.escadas[chave(velho)] = true return end
  local l = {}
  for x = -1, 1 do for y = -1, 1 do local q = { x = velho.x + x, y = velho.y + y, z = velho.z } if amarelo(q) then l[#l + 1] = chave(q) end end end
  if #l <= 3 then for _, c in ipairs(l) do cfg.escadas[c] = true end end
end)
-- este caminho pisa numa escada antes de chegar?
function Pala.pisaEscada(de, dirs, dest)
  local o = de
  for _, d in ipairs(dirs or {}) do
    if not VET[d] then return false end
    o = mover(o, d)
    if not (dest and o.x == dest.x and o.y == dest.y) and (passagem(o) or portal(o)) then return true end
  end
  return false
end
local DIAG = { [4] = { 0, 1 }, [5] = { 2, 1 }, [6] = { 2, 3 }, [7] = { 0, 3 } }
local function solto(p)
  local t = g_map.getTile(p)
  if not t or not t:isWalkable() or not t:isPathable() or t:hasCreature() or portal(p) then return false end
  return not Pala.corEscada(p)
end
-- caminho curto em volta de um quadrado ruim, so pelo que esta na tela
local function contornar(a, b, evitar)
  local fila, de, i = { a }, { [chave(a)] = false }, 1
  while fila[i] and i <= 260 do
    local o = fila[i]
    i = i + 1
    if o.x == b.x and o.y == b.y then
      local r = {}
      while de[chave(o)] do local x = de[chave(o)] table.insert(r, 1, x.d) o = x.p end
      return r
    end
    for d = 0, 7 do
      local q = mover(o, d)
      if de[chave(q)] == nil and dist(a, q) <= 8 and (q.x == b.x and q.y == b.y or solto(q) and not (evitar and evitar[chave(q)])) then
        de[chave(q)] = { p = o, d = d }
        fila[#fila + 1] = q
      end
    end
  end
end
local function limpar(q, dest, dirs, evitar, toda) -- toda: desvia de qualquer quadrado com cor de escada, nao so das que tenho certeza. Tira os quadrados proibidos do meio do caminho; nil se nao da
  local function ruim(o) return not (o.x == dest.x and o.y == dest.y) and (portal(o) or passagem(o) or toda and amarelo(o) or evitar ~= nil and evitar[chave(o)] == true) end
  local o, r, i = q, {}, 1
  while dirs[i] do
    local n = mover(o, dirs[i])
    if ruim(n) then
      local j = i
      while dirs[j] and ruim(n) do j = j + 1 if dirs[j] then n = mover(n, dirs[j]) end end
      if not dirs[j] then return nil end -- acaba em cima de um
      local volta = contornar(o, n, evitar)
      if not volta then return nil end
      for _, d in ipairs(volta) do r[#r + 1] = d end
      o, i = n, j + 1
    else r[#r + 1] = dirs[i] o, i = n, i + 1 end
  end
  return r
end
-- Colado numa escada nao da para confiar na conta: se um passo falha (bicho na frente) o servidor pula so ele e segue os outros, um
-- quadrado para o lado, e isso cai em cima da escada. Entao a ordem longa acaba antes de chegar perto, e dali vai um passo por vez, cada
-- um so depois de ver o anterior na tela
local function coladoEscada(o)
  for x = -1, 1 do for y = -1, 1 do local q = { x = o.x + x, y = o.y + y, z = o.z } if passagem(q) or portal(q) then return true end end end
  return false
end
local lista, listaEm = {}, -1e9
local function escadasPerto(p)
  passagem(p) -- atualiza a lista das rotas
  if now - listaEm > 3000 then
    lista, listaEm = {}, now
    local certos = {}
    for k, n in pairs(lerSabidos()) do if (tonumber(n) or 0) >= 2 then certos[k] = true end end
    for _, t in ipairs({ cfg.escadas, daRota, cfg.portais, BURACO, certos }) do
      for k in pairs(t) do
        local x, y, a = tostring(k):match("^(%d+),(%d+),(%d+)$")
        if x then lista[#lista + 1] = { x = tonumber(x), y = tonumber(y), z = tonumber(a) } end
      end
    end
  end
  local r = {}
  for _, e in ipairs(lista) do if e.z == p.z and math.max(math.abs(e.x - p.x), math.abs(e.y - p.y)) <= 80 then r[#r + 1] = e end end
  return r
end
-- ate onde a ordem pode ir sem risco, mesmo que o servidor pule ate 3 passos dela
local function semRisco(x, dirs, dest, p, n)
  local perto = escadasPerto(x)
  if #perto == 0 then return #dirs end
  local desl = { ["0,0"] = { 0, 0, 0 } } -- quanto o char pode estar deslocado, e quantos passos pulados isso custa
  local f = #R.fila > 0 and R.fila or R.solta and now - R.solta.t < 700 and R.solta.f or {}
  local o = p
  for k = 0, math.min(#f, n + 3) do -- com lag o servidor pode estar uns passos antes ou depois de onde eu acho
    if k > 0 then o = mover(o, f[k]) end
    local a, b = o.x - x.x, o.y - x.y
    if not desl[a .. "," .. b] then desl[a .. "," .. b] = { a, b, math.min(2, math.abs(k - n)) } end
  end
  for i, d in ipairs(dirs) do
    local mais = {}
    for _, o in pairs(desl) do
      if o[3] < 3 then
        local a, b = o[1] - VET[d][1], o[2] - VET[d][2]
        local k = a .. "," .. b
        local ja = desl[k] or mais[k]
        if not ja or ja[3] > o[3] + 1 then mais[k] = { a, b, o[3] + 1 } end
      end
    end
    for k, o in pairs(mais) do desl[k] = o end
    x = mover(x, d)
    for _, e in ipairs(perto) do
      local a, b = e.x - x.x, e.y - x.y
      if math.abs(a) <= 3 and math.abs(b) <= 3 and desl[a .. "," .. b] and not (e.x == dest.x and e.y == dest.y) then return i - 1 end
    end
  end
  return #dirs
end
local function seguro(p, n, dirs, dest)
  local x = p
  for k = 1, n do x = mover(x, R.fila[k]) end
  local ate, cortar = semRisco(x, dirs, dest, p, n), nil
  for i, d in ipairs(dirs) do
    x = mover(x, d)
    if i > ate or coladoEscada(x) then cortar = i break end
  end
  if not cortar then return dirs end
  local r = {}
  if cortar > 1 then for k = 1, cortar - 1 do r[k] = dirs[k] end return r, true end
  if #R.fila > 0 or now - (R.solta and R.solta.t or -1e9) < 450 then return r, true end
  return { dirs[1] }, true
end
local function reta(p, d, evitar)
  local v = DIAG[d]
  local function serve(o) return solto(o) and not (evitar and evitar[o.x .. "," .. o.y .. "," .. o.z]) end
  if serve(mover(p, v[1])) then return v[1], v[2] end
  if serve(mover(p, v[2])) then return v[2], v[1] end
end
local function mandar(q, n, dirs, op, dest)
  local igual = #R.fila - n == #dirs
  for i, d in ipairs(dirs) do if R.fila[n + i] ~= d then igual = false break end end
  R.dest, R.prec, R.dono = { x = dest.x, y = dest.y, z = dest.z }, op.prec or 1, op.dono
  if igual then return true end
  if n > 0 and now - R.enviou < 80 then return true end -- o servidor derruba quem manda pacote demais
  local parado = #R.fila == 0 and not player:isWalking()
  local nova = {}
  for i = 1, n do nova[i] = R.fila[i] end
  for _, d in ipairs(dirs) do nova[#nova + 1] = d end
  R.fila, R.enviou = nova, now
  if parado then R.livre = now - R.ult > dura(R.ultDir) + 30 R.partida = now end
  if g_game.isFollowing() then g_game.cancelFollow() end
  g_game.autoWalk(dirs, { x = 0, y = 0, z = 0 })
  return true
end

-- dest: para onde. op: prec (parar a quantos sqm), raio, max (passos por ordem), fixo (o destino nao se mexe), tent (jeitos de achar o
-- caminho, em ordem), evitar (quadrados que nao pode pisar), mais (passo extra no fim, para entrar na escada sem parar), dono. Devolve false se nao tem caminho
function Pala.liso(dest, op)
  op = op or {}
  if op.dono == "alvo" and Pala.questAtiva() then return false end
  local prec = op.prec or 1
  if op.dono == "cave" or op.dono == "ida" or op.dono == "caca" then Pala.querIr = { x = dest.x, y = dest.y, z = dest.z, t = now } end -- nave.lua: os MCs saem da frente
  local p = olhar()
  if dest.z ~= p.z then return false end
  if travou() then R.solta = { f = R.fila, t = now } R.fila, R.dest, R.partida = {}, nil, nil end -- pode ser so ping: a ordem velha ainda pode chegar la
  local q, n, duvida = previsao(p)
  if duvida then return true end -- daqui a pouco o passo aparece e a conta fica certa
  local final = fim(p)
  if op.fixo and #R.fila > n and R.dest and dist(R.dest, dest) == 0 and R.prec == prec then return true end -- ja estou indo, pelo mesmo caminho
  if dist(q, dest) <= prec and not op.mais then
    if #R.fila > n and dist(final, dest) > prec then Pala.pararPassos() end
    return true
  end
  local relo = relogio.millis()
  if now < livreEm and #R.fila > n then return true end
  local d = dist(q, dest)
  local dirs
  if d > prec then
    for _, t in ipairs(op.tent or { {}, { ignoreCreatures = true } }) do
      local par = { ignoreNonPathable = true, precision = prec, allowUnseen = true, allowOnlyVisibleTiles = false }
      for k, v in pairs(t) do par[k] = v end
      if t.pisoLimpo then par.pisoLimpo, par.ignoreNonPathable = nil, nil end
      dirs = findPath(q, dest, op.raio or math.min(70, d + 12), par)
      if dirs and #dirs > 0 then dirs = limpar(q, dest, dirs, op.evitar, true) or limpar(q, dest, dirs, op.evitar) end
      if dirs and #dirs > 0 or dirs and d <= (par.precision or 0) then break end
      dirs = nil
    end
  else dirs = {} end
  local custo = relogio.millis() - relo
  if custo > 8 then livreEm = now + math.min(3000, custo * 8) end -- conta pesada: descansa, para o client nao engasgar
  if not dirs then return false end
  local r, onde, cheio = {}, q, false
  for _, x in ipairs(dirs) do
    if op.max and #r >= op.max then cheio = true break end
    local a, b
    if x > 3 and cfg.custoDiagonal > 2.2 then a, b = reta(onde, x, op.evitar) end -- dois passos retos chegam antes de uma diagonal
    if a then r[#r + 1] = a r[#r + 1] = b else r[#r + 1] = x end
    onde = mover(onde, x)
  end
  if op.mais and not cheio then r[#r + 1] = op.mais end
  if #r == 0 then return true end
  -- o caminho que ja esta andando serve tao bem quanto o novo: nao troca, para nao tremer
  if not op.mais and #R.fila > n and #R.fila - n <= #r and dist(final, dest) <= prec then return true end
  if not op.mais then
    local cortou
    r, cortou = seguro(p, n, r, dest)
    if cortou and #r == 0 then -- espera o passo que ja mandei aparecer (a ordem que esta no ar acaba antes da escada)
      return true
    end
  end
  return mandar(q, n, r, op, dest)
end
