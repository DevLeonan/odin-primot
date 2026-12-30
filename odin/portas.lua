-- PORTAS (30/12): o MC nao abria porta e ficava preso atras dela. Porta fechada = quadrado que nao da para pisar, com item de porta em cima.
-- Reconhece pela marca de porta do proprio client, pela lista do vBot e pelo que VOCE abre: o tipo que voce abriu uma vez fica guardado para todos
local EU = player:getName()
local ARQ = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/portas.json"
local PORTA = {}
for _, id in ipairs({ 5007, 8265, 1629, 1632, 5129, 6252, 6249, 7715, 7712, 7714, 7719, 6256, 1669, 1672, 5125, 5115, 5124, 17701, 17710, 1642, 6260, 5107, 4912, 6251, 5291, 1683, 1696, 1692, 5006,
  2179, 5116, 11705, 30772, 30774, 6248, 5735, 5732, 5120, 23873, 5736, 6264, 5122, 30049, 30042, 7727 }) do PORTA[id] = true end
local function perto(a, b) return a.z == b.z and getDistanceBetween(a, b) or 999 end
local minhas, tenta = {}, nil -- as que abri agora ha pouco (vao no meu estado)
local sab, sabEm = {}, -1e9
local function sabidas()
  if now - sabEm > 20000 then
    sabEm = now
    local ok, t = pcall(function() return g_resources.fileExists(ARQ) and json.decode(g_resources.readFileContents(ARQ)) end)
    sab = ok and type(t) == "table" and t or sab
  end
  return sab
end
local function fechada(p) local t = g_map.getTile(p) return t ~= nil and not t:isWalkable(true) end
local function coisaDe(p)
  local t = g_map.getTile(p)
  t = t and t:getTopUseThing()
  if t and not t:isCreature() and not t:isContainer() and not t:isPickupable() then return t end
end
local function ehPorta(p, a, b) -- a porta fechada deste quadrado
  if not fechada(p) then return end
  local t = coisaDe(p)
  if not t then return end
  if PORTA[t:getId()] or sabidas()[tostring(t:getId())] then return t end
  local ok, l = pcall(function() return t:getLensHelp() end)
  if ok and (l == 1104 or l == 1105) then return t end
  for _, dele in ipairs({ a or {}, b or {} }) do for _, q in ipairs(dele) do if q.x == p.x and q.y == p.y and q.z == p.z then return t end end end
end
onUse(function(p)
  if p.x == 0xFFFF or now - (Pala.usoDoBugmap or -1000) <= 200 or p.z ~= posz() or getDistanceBetween(p, pos()) > 2 or not fechada(p) then return end
  local t = coisaDe(p)
  if t then tenta = { t = now, pos = { x = p.x, y = p.y, z = p.z }, id = t:getId() } end
end)
macro(150, function() -- usei e abriu (ou entrei no vao dela): era porta
  local a = tenta
  if not a then return end
  if now - a.t > 2500 or a.pos.z ~= posz() then tenta = nil return end
  if fechada(a.pos) and getDistanceBetween(a.pos, pos()) > 0 then return end
  tenta = nil
  local s = sabidas()
  if not PORTA[a.id] and not s[tostring(a.id)] then
    s[tostring(a.id)] = 1
    pcall(function() g_resources.writeFileContents(ARQ, json.encode(s)) end)
    Pala.arquivo("piloto.txt", "aprendi a porta " .. a.id)
  end
  for i = #minhas, 1, -1 do if perto(minhas[i], a.pos) == 0 then table.remove(minhas, i) end end
  table.insert(minhas, a.pos)
  if #minhas > 6 then table.remove(minhas, 1) end
  Pala.redePorta(a.pos)
end)
function Pala.portasEstado() return #minhas > 0 and minhas or nil end

-- tem uma porta fechada entre eu e quem eu sigo? A que deixa o caminho mais curto
local vi, ruim, abrindo = { t = -1e9 }, {}, nil
local function trajeto(a, b) -- quantos passos, ou nada
  if perto(a, b) <= 1 then return 1 end
  local c = findPath(a, b, 22, { ignoreNonPathable = true, precision = 1, ignoreCreatures = true, allowUnseen = true })
  return c and #c or nil
end
function Pala.portaNoCaminho(L, lid)
  local p, alvo = pos(), L.pos
  local d = perto(p, alvo)
  if d < 2 or d > 14 then abrindo, vi.q = nil, nil return end
  if now - vi.t < 400 then return vi.q end
  vi = { t = now }
  local l = {}
  for dx = -8, 8 do for dy = -6, 6 do
    local q = { x = p.x + dx, y = p.y + dy, z = p.z }
    local s = perto(p, q) + perto(q, alvo)
    if s <= d + 10 and (dx ~= 0 or dy ~= 0) and (ruim[q.x .. "," .. q.y] or -1e9) < now and ehPorta(q, L.portas, lid and lid.portas) then q.s = s l[#l + 1] = q end
  end end
  if #l == 0 then abrindo = nil return end
  local direto = trajeto(p, alvo)
  if direto and direto <= d + 3 then abrindo = nil return end -- da para ir andando
  table.sort(l, function(a, b) return a.s < b.s end)
  local q, custo, meio
  for i = 1, math.min(4, #l) do
    local a = trajeto(p, l[i])
    local b = a and trajeto(l[i], alvo)
    if b then if not custo or a + b < custo then q, custo = l[i], a + b end
    elseif a and perto(l[i], alvo) < d and not meio then meio = l[i] end -- atras desta ainda tem outra porta
  end
  if q and direto and direto <= custo + 4 then q = nil elseif not q and not direto then q = meio end
  if not q then abrindo = nil end
  vi.q = q
  return q
end
-- abre. Devolve o quadrado para onde andar, enquanto estou longe dela
function Pala.abrirPorta(q, membros)
  if perto(pos(), q) > 1 then return q end
  if not abrindo or perto(abrindo.q, q) > 0 then abrindo = { q = q, t = now, em = -1e9, n = 0 } end
  if Pala.donoDoPasso() == "nave" then Pala.pararPassos() end
  local vez = 8
  for i, n in ipairs(membros or {}) do if n == EU then vez = math.min(i, 8) break end end
  -- um de cada vez: dois usando juntos abrem e fecham
  if now - abrindo.t < 100 + (vez - 1) * 220 or now - abrindo.em < 900 or not fechada(q) then return end
  local coisa = coisaDe(q)
  if not coisa then return end
  abrindo.em, abrindo.n = now, abrindo.n + 1
  if abrindo.n > 6 then
    ruim[q.x .. "," .. q.y], abrindo, vi.q = now + 15000, nil, nil
    return Pala.arquivo("piloto.txt", "nave: a porta " .. q.x .. "," .. q.y .. "," .. q.z .. " (item " .. coisa:getId() .. ") nao abre para mim")
  end
  Pala.usoDoBugmap, tenta = now, { t = now, pos = { x = q.x, y = q.y, z = q.z }, id = coisa:getId() }
  g_game.use(coisa)
end
