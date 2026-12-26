-- CORRIDA (estilo bugmap): segure WASD e o char corre pelo melhor caminho, desviando de
-- monstro, player, parede, fogo e buraco. Metodo classico do bugmap: "use" num piso adiante, e quem
-- acha o caminho e o SERVIDOR, a partir de onde o char esta de verdade (o client so sabe com atraso do ping).
-- Nao atravessa parede nem passa da velocidade do char. Se o servidor nao andar, usa o clique no mapa.
-- Funciona com WASD, QEZC, setas e numpad. Escadas e portas continuam no passo normal.
Pala.usarAba("Main")
Pala.titulo("Bugmap (WASD)", true)
Pala.switch("bugmap", "Correr e desviar", "Segure WASD: corre pelo melhor caminho desviando de tudo. O chat fica desligado (Enter escreve)")
Pala.slider("bugmapDist", "Olhar %d sqm a frente", 3, 7)
if type(cfg.bugmapVolta) ~= "number" then cfg.bugmapVolta = 16 end
Pala.slider("bugmapVolta", "Dar volta de ate %d sqm", 4, 24)
Pala.tecla("teclaBugmap", "Tecla liga/desliga", nil, function()
  Pala.toggle("bugmap")
  Pala.aviso(cfg.bugmap and "Bugmap LIGADO" or "Bugmap desligado", cfg.bugmap and "ok" or nil)
end)

local gw = modules.game_walking
local VETOR = { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 } }

local ultimaTecla, correndo, teclaDir = -10000, nil, nil
local function sinal(n) return n > 0 and 1 or n < 0 and -1 or 0 end

-- le o teclado direto (como o script classico), sem depender de o client repassar a tecla.
-- letras so valem com o chat desligado; setas e numpad valem sempre
local teclado = modules.corelib.g_keyboard
local TECLAS = { { "W", 0, true }, { "D", 1, true }, { "S", 2, true }, { "A", 3, true }, { "E", 4, true }, { "C", 5, true }, { "Z", 6, true }, { "Q", 7, true },
  { "Up", 0 }, { "Right", 1 }, { "Down", 2 }, { "Left", 3 }, { "Numpad8", 0 }, { "Numpad6", 1 }, { "Numpad2", 2 }, { "Numpad4", 3 },
  { "Numpad9", 4 }, { "Numpad3", 5 }, { "Numpad1", 6 }, { "Numpad7", 7 } }
local function apertadas()
  local l = {}
  if not teclado or teclado.getModifiers() ~= 0 then return l end -- Ctrl/Shift/Alt: virar, atalhos
  local letras = not modules.game_console.isChatEnabled()
  for _, t in ipairs(TECLAS) do
    if (letras or not t[3]) and teclado.isKeyPressed(t[1]) then table.insert(l, t[2]) end
  end
  return l
end

Pala.teclasDeAndar = apertadas

-- soma das teclas apertadas agora: W+D vira nordeste, W+S se anulam
local lidas = {}
local function direcao()
  if #lidas > 0 then
    local dx, dy = 0, 0
    for _, d in ipairs(lidas) do dx, dy = dx + VETOR[d][1], dy + VETOR[d][2] end
    return sinal(dx), sinal(dy)
  end
  local dx, dy = 0, 0
  for _, d in ipairs(gw.smartWalkDirs or {}) do
    if VETOR[d] then dx, dy = dx + VETOR[d][1], dy + VETOR[d][2] end
  end
  -- o client esquece as teclas quando o foco da tela muda, mesmo com a tecla ainda apertada
  if #(gw.smartWalkDirs or {}) == 0 and teclaDir and now - ultimaTecla < 150 then return VETOR[teclaDir][1], VETOR[teclaDir][2] end
  return sinal(dx), sinal(dy)
end

local function escada(p)
  local cor = g_map.getMinimapColor(p)
  return cor >= 210 and cor <= 213
end
local function livre(p)
  local tile = g_map.getTile(p)
  return tile and tile:isWalkable() and tile:isPathable() and not tile:hasCreature() and not escada(p)
end

-- melhor ponto da tela para onde correr, contando a volta em torno de parede, pedra, agua e bicho.
-- cada sqm ganho na direcao da tecla vale 4 passos; nil = nada a frente, usar o passo normal
local function escolher(p, dx, dy)
  if escada({ x = p.x + dx, y = p.y + dy, z = p.z }) then return end -- voce quer entrar nela
  local max = cfg.bugmapDist
  for n = 1, max do -- para antes da escada, para nao trocar de andar correndo
    if escada({ x = p.x + dx * n, y = p.y + dy * n, z = p.z }) then max = n - 1 break end
  end
  local volta = cfg.bugmapVolta
  local caminhos = findAllPaths(p, max + volta, {})
  local diagonal = dx ~= 0 and dy ~= 0
  local lista = {}
  for x = -8, 8 do
    for y = -6, 6 do
      local avanco, lado
      if diagonal then
        avanco, lado = (x * dx + y * dy) / 2, math.abs(x * dx - y * dy) / 2
      else
        avanco, lado = x * dx + y * dy, math.abs(x * dy) + math.abs(y * dx)
      end
      if avanco > 0 and avanco <= max then
        local d = { x = p.x + x, y = p.y + y, z = p.z }
        local no = caminhos[d.x .. "," .. d.y .. "," .. d.z]
        if no and livre(d) then
          table.insert(lista, { d = d, avanco = avanco, teto = avanco * 4 - math.max(math.abs(x), math.abs(y)) - lado * 0.4, lado = lado })
        end
      end
    end
  end
  table.sort(lista, function(a, b) return a.teto > b.teto end)
  local melhor, nota
  for _, c in ipairs(lista) do
    if nota and c.teto <= nota then break end -- o resto nao tem como ser melhor
    local passos = translateAllPathsToPath(caminhos, c.d)
    if #passos > 0 and #passos <= c.avanco + c.lado + volta then
      local s = c.avanco * 4 - #passos - c.lado * 0.4
      if not diagonal then
        for _, dir in ipairs(passos) do if dir > 3 then s = s - 0.7 end end -- diagonal custa mais tempo
      end
      if not nota or s > nota then melhor, nota = { passos = passos, fim = c.d }, s end
    end
  end
  return melhor
end

-- piso que da para dar "use" sem abrir nada: nem corpo, bau, porta ou alavanca
local function alvoDoUse(p)
  local tile = g_map.getTile(p)
  local t = tile and tile:getTopUseThing()
  if not t or t:isCreature() or t:isContainer() or t:isPickupable() then return end
  return t
end

-- diario do bugmap: tecla, de onde, para onde e por qual metodo
local diario = {}
local function anotar(text)
  table.insert(diario, os.date("%H:%M:%S") .. " " .. now % 100000 .. " " .. text)
  if #diario > 250 then table.remove(diario, 1) end
end
local gravado = 0
macro(3000, function()
  if #diario == 0 or gravado == diario[#diario] or not Pala.logRemoto then return end
  gravado = diario[#diario]
  g_resources.writeFileContents(OdinPasta .. "/bugmap.txt", table.concat(diario, "\n") .. "\n")
end)

local falhasUse, semUseAte = 0, 0
local function correr(r)
  local coisa = now >= semUseAte and alvoDoUse(r.fim)
  if coisa then
    Pala.usoDoBugmap = now -- a gravacao de caminho ignora este "use"
    g_game.use(coisa)
    return "use"
  end
  g_game.autoWalk(r.passos, { x = 0, y = 0, z = 0 })
  return "clique"
end

local function parar()
  if not correndo then return end
  correndo = nil
  g_game.stop()
end

function Pala.podeCorrer()
  return cfg.bugmap and not Pala.pausado() and hppercent() > 0
end

-- a tecla continua sendo tratada pelo client; aqui so trocamos o passo unico pela corrida
if not gw.tyrPasso then gw.tyrPasso = gw.smartWalk end
local passoNormal = gw.tyrPasso
local bloqueado = false -- nada a frente: usa o passo normal (escada, porta, parede)
gw.smartWalk = function(dir, ticks)
  -- bot desligado: o macro abaixo para de bater ponto e o client volta ao normal sozinho
  if not cfg.bugmap or os.time() - (gw.tyrVivo or 0) > 1 or not Pala.podeCorrer() then return passoNormal(dir, ticks) end
  ultimaTecla, teclaDir, Pala.ultimoSmart = now, VETOR[dir] and dir or nil, now
  if bloqueado then return passoNormal(dir, ticks) end
end

-- segunda trava: qualquer passo nativo no meio da corrida mandaria "parar" e cancelaria o desvio
if not gw.tyrWalk then gw.tyrWalk = gw.walk end
local nativos = 0
gw.walk = function(dir, ticks)
  if correndo and cfg.bugmap and os.time() - (gw.tyrVivo or 0) <= 1 and now - ultimaTecla < 300 and not bloqueado then nativos = nativos + 1 return end
  return gw.tyrWalk(dir, ticks)
end

-- o TargetBot tambem anda (lurar, manter distancia): enquanto voce segura a tecla, ele so ataca
schedule(500, function()
  local andarAlvo = TargetBot.walk
  TargetBot.walk = function()
    if cfg.bugmap and now - ultimaTecla < 700 then return end
    return andarAlvo()
  end
end)

local ligado = false
macro(50, function()
  gw.tyrVivo = os.time()
  if cfg.bugmap and not ligado then
    -- o WASD so anda com o chat desligado
    local chat = modules.game_console
    if chat.isChatEnabled() then chat.disableChat() end
  end
  ligado = cfg.bugmap
  lidas = cfg.bugmap and apertadas() or {}
  if #lidas > 0 then ultimaTecla = now end
  local dx, dy = direcao()
  if not Pala.podeCorrer() or (dx == 0 and dy == 0) or now - ultimaTecla > 1000 then
    bloqueado = false
    return parar()
  end
  -- quem manda agora e voce: CaveBot e perseguicao esperam
  CaveBot.delay(700)
  if g_game.isFollowing() then g_game.cancelFollow() end
  if g_game.getChaseMode() == 1 then g_game.setChaseMode(0) end -- senao o ataque puxa o char de volta

  local p, c = pos(), correndo
  if c then
    if p.x ~= c.x or p.y ~= c.y or p.z ~= c.z then c.x, c.y, c.z, c.andou, c.saiu = p.x, p.y, p.z, now, true end
    local mudou = c.dx ~= dx or c.dy ~= dy
    local chegando = p.z ~= c.fim.z or getDistanceBetween(p, c.fim) <= 2 and getDistanceBetween(p, c.fim) < c.dist
    local preso = now - c.andou > math.max(350, player:getStepDuration() + 200)
    local entrou = now - c.t > 150 and not livre(c.fim) and getDistanceBetween(p, c.fim) > 0 -- alguem parou no destino
    if not (mudou or preso) and (now - c.t < 150 or not (chegando or entrou)) then return end
  end

  -- mandou dar "use" e o char nem saiu do lugar: 3 vezes seguidas, usa o clique no mapa por 15s
  if c and c.modo == "use" and now - c.t > 300 then
    if c.saiu then falhasUse = 0
    else
      falhasUse = falhasUse + 1
      if falhasUse >= 3 then falhasUse, semUseAte = 0, now + 15000 anotar("use nao andou: clique no mapa") end
    end
  end
  local r = escolher(p, dx, dy)
  bloqueado = r == nil
  if not r then anotar("tecla " .. dx .. "," .. dy .. " em " .. p.x .. "," .. p.y .. ": sem saida, passo normal")
    parar()
    -- escada ou porta: se o client nao repassou a tecla, da o passo daqui
    if #lidas > 0 and now - (Pala.ultimoSmart or -1000) > 250 then passoNormal(lidas[1], 1) end
    return
  end
  if c and not (c.dx ~= dx or c.dy ~= dy) and now - c.andou <= 350 and c.fim.x == r.fim.x and c.fim.y == r.fim.y then return end
  local modo = correr(r)
  anotar("tecla " .. dx .. "," .. dy .. " de " .. p.x .. "," .. p.y .. " para " .. r.fim.x .. "," .. r.fim.y .. " (" .. #r.passos .. " passos) " .. modo .. (c and now - c.andou > 350 and " preso" or "") .. " teclas " .. #lidas .. "/" .. #(gw.smartWalkDirs or {}) .. (nativos > 0 and " nativos " .. nativos or ""))
  nativos = 0
  correndo = { modo = modo, dx = dx, dy = dy, fim = r.fim, t = now, andou = now, dist = getDistanceBetween(p, r.fim), x = p.x, y = p.y, z = p.z }
end)
