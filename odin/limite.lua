-- LIMITE DE MORTES, por player: um char da nave morreu X vezes para o MESMO player. Ai a nave ignora ESSE player por 1 hora: nao vai atras
-- dele nem para ajudar. Contra qualquer outro ela so espera 15 min (contados da ultima morte para ele) e volta a ajudar.
-- Nunca para de upar: troca de hunt e segue. Atacada na propria hunt, continua se defendendo.
-- Quem decide e o lider; os MCs so informam a conta deles no arquivo da nave.
local HORA, OUTROS = 3600, 900
local function dados()
  if type(cfg.limite) ~= "table" or type(cfg.limite.por) ~= "table" or type(cfg.limite.ig) ~= "table" then cfg.limite = { por = {}, ig = {}, t = 0, tre = 0 } end
  return cfg.limite
end
local function maximo() return tonumber(cfg.limiteMortes) or 0 end
local function limpar(l) for k, r in pairs(l) do if type(r) ~= "table" or os.time() - (tonumber(r.t) or 0) >= HORA then l[k] = nil end end end
-- quem me matou na ultima hora: { nome, n, t }
function Pala.limiteLista()
  local d, l = dados(), {}
  limpar(d.por)
  for _, r in pairs(d.por) do l[#l + 1] = { nome = r.nome, n = r.n, t = r.t } end
  table.sort(l, function(a, b) return a.n > b.n end)
  return l
end
function Pala.limiteConta() local r = Pala.limiteLista()[1] return r and r.n or 0 end
-- este player esta ignorado agora
function Pala.limiteBloqueado(nome)
  if maximo() <= 0 or type(nome) ~= "string" then return false end
  local r = dados().ig[nome:lower()]
  return type(r) == "table" and os.time() - (tonumber(r.t) or 0) < HORA
end
function Pala.limiteIgnorados()
  local l = {}
  if maximo() > 0 then for _, r in pairs(dados().ig) do if type(r) == "table" and Pala.limiteBloqueado(r.nome) then l[#l + 1] = r.nome end end end
  table.sort(l)
  return l
end
-- os 15 min sem ajudar ninguem
function Pala.limiteTregua() return maximo() > 0 and os.time() - (tonumber(dados().tre) or 0) < OUTROS end
function Pala.limiteNega(nome) return Pala.limiteTregua() or Pala.limiteBloqueado(nome) end
-- pausa opcional no templo depois de cada morte com o limite estourado (0 = sai na hora)
function Pala.limiteEsperar()
  local m = tonumber(cfg.limitePausa) or 0
  if m <= 0 or maximo() <= 0 then return 0 end
  local ate = (tonumber(dados().tre) or 0) + m * 60
  return ate > os.time() and ate or 0
end

local function estourou(quem, r)
  local d, nome, t = dados(), r.nome, tonumber(r.t) or 0
  if type(nome) ~= "string" or os.time() - t >= HORA then return end
  local k = nome:lower()
  if d.ig[k] and t <= (tonumber(d.ig[k].t) or 0) then return end
  local novo = not Pala.limiteBloqueado(nome)
  limpar(d.ig)
  d.ig[k] = { nome = nome, t = t }
  d.tre = math.max(tonumber(d.tre) or 0, t)
  if novo then
    Pala.arquivo("piloto.txt", "LIMITE DE MORTES: " .. quem .. " morreu " .. r.n .. " vezes para " .. nome .. ". 1 h sem ir atras dele; contra os outros, volta a ajudar em 15 min")
    Pala.aviso(quem .. " morreu " .. r.n .. " vezes para " .. nome .. ": vou ignorar ele por 1 hora e seguir upando em outra hunt.", "perigo")
  end
  saveConfig()
end
-- o lider olha a propria conta e a de cada um da nave
function Pala.limiteVer()
  local max = maximo()
  if max <= 0 or Pala.naveMC() then return end
  for _, r in ipairs(Pala.limiteLista()) do if r.n >= max then estourou(player:getName(), r) end end
  local G = Pala.naveOn() and Pala.naveGrupo() or nil
  for _, nome in ipairs(type(G) == "table" and G.so or {}) do
    local s = Pala.naveVivo(nome)
    for _, r in ipairs(s and type(s.lim) == "table" and s.lim or {}) do if (tonumber(r.n) or 0) >= max then estourou(nome, r) end end
  end
  local c = cfg.caca
  if type(c) == "table" and c.reforco and not c.manda and hppercent() > 0 and Pala.limiteNega(c.nome) then Pala.pararCaca("limite de mortes, volto a upar") end
end

local vivo = hppercent() > 0
macro(200, function()
  local agora = hppercent() > 0
  if vivo and not agora then
    local d, pk = dados(), Pala.quemMeMatou()
    if pk and os.time() - (tonumber(d.t) or 0) > 12 then -- a mesma morte nao conta duas vezes quando o bot recarrega no meio
      limpar(d.por)
      local k = pk:lower()
      d.t = os.time()
      d.por[k] = { nome = pk, n = (d.por[k] and d.por[k].n or 0) + 1, t = d.t }
      saveConfig()
    end
  end
  vivo = agora
end)
macro(500, function() Pala.limiteVer() end)
