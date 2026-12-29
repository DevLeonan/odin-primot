-- LONGE DA ROTA (29/12): o Knight foi parar a 85 sqm do caminho gravado. O CaveBot nao acha rota tao longe e ele ficou 2 min parado ate ir ao templo.
-- Agora: cacando e longe de todos os pontos deste andar por 4 s, volta andando ate o mais perto. Sem caminho, vai ao templo na hora
local cfg = storage.pala
local longeDesde, volta = nil, nil
local function dist(a, b) return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) end
local function perto(p) -- o ponto mais perto neste andar, a distancia, e a maior perna da rota
  local melhor, d, perna, antes = nil, nil, 0, nil
  for _, w in ipairs(CaveBot.actionList and CaveBot.actionList:getChildren() or {}) do
    local x, y, z
    if w.action == "goto" then x, y, z = tostring(w.value):match("^%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)") end
    local q = x and { x = tonumber(x), y = tonumber(y), z = tonumber(z) }
    if q and antes and antes.z == q.z then perna = math.max(perna, dist(antes, q)) end
    antes = q or antes
    if q and q.z == p.z then
      local n = dist(p, q)
      if not d or n < d then melhor, d = q, n end
    end
  end
  return melhor, d, perna
end
local function parar() longeDesde, volta = nil, nil end
macro(300, function()
  if CaveBot.isOff() or hppercent() <= 0 or Pala.naveMC() or Pala.voltando() or Pala.indo() or Pala.medindo() or Pala.explorando() or Pala.revidando()
    or Pala.cacaAtiva() or Pala.bossando() or Pala.noTemplo() or #Pala.teclasDeAndar() > 0 then return parar() end
  local p = pos()
  local w, d, perna = perto(p)
  if not w then return parar() end -- andar que a cave nao usa: piloto.lua cuida
  if volta then
    if d <= 6 then
      Pala.arquivo("piloto.txt", "de volta na rota em " .. math.floor((now - volta.t) / 1000) .. " s")
      parar()
      return CaveBot.gotoNextWaypointInRange()
    end
    if p.x ~= volta.x or p.y ~= volta.y then volta.x, volta.y, volta.andou = p.x, p.y, now end
    if now - volta.andou > 8000 or now - volta.t > 90000 then
      parar()
      return Pala.voltarTemplo("longe da rota em " .. p.x .. "," .. p.y .. "," .. p.z, cfg.rotas and cfg.rotas[storage._configs.cavebot_configs.selected] and "cave" or "parar")
    end
    CaveBot.delay(700)
    Pala.liso(volta.alvo, { prec = 1, fixo = true, raio = 127, dono = "cave" })
    return
  end
  if d <= math.max(30, perna) then longeDesde = nil return end
  longeDesde = longeDesde or now
  if now - longeDesde < 4000 then return end
  volta = { t = now, andou = now, x = p.x, y = p.y, alvo = w }
  Pala.arquivo("piloto.txt", "longe da rota em " .. p.x .. "," .. p.y .. "," .. p.z .. " (" .. d .. " sqm): voltando para " .. w.x .. "," .. w.y)
end)
