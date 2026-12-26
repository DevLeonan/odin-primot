-- RIVAIS: historico de todas as brigas (nao zera na virada do dia). Cada char escreve so o proprio arquivo (nave/hist_<char>.json) e le o de todos.
local D = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave"
local EU = player:getName()
local MEU = D .. "/hist_" .. EU:gsub("[^%w]", "_") .. ".json"
local function ler(f)
  local ok, t = pcall(function() return g_resources.fileExists(f) and json.decode(g_resources.readFileContents(f)) end)
  return ok and type(t) == "table" and type(t.l) == "table" and t or nil
end
local meu = ler(MEU)
local function gravar() pcall(function() g_resources.writeFileContents(MEU, json.encode(meu)) end) end
if not meu then -- primeira vez: traz o que ja estava anotado em mortes.txt e abates.txt
  meu = { l = {} }
  local ano = tonumber(os.date("%Y"))
  for _, x in ipairs({ { "mortes.txt", "morto por player: (.-) em %d", "eles" }, { "abates.txt", "abati (.+)$", "nos" } }) do
    local ok, txt = pcall(function() local f = OdinPasta .. "/" .. x[1] return g_resources.fileExists(f) and g_resources.readFileContents(f) or "" end)
    for linha in tostring(ok and txt or ""):gmatch("[^\r\n]+") do
      local dd, mm, h, m, s = linha:match("^(%d%d)/(%d%d) (%d%d):(%d%d):(%d%d)")
      local nome = linha:match(x[2])
      if dd and nome and not Pala.meuChar(nome) then
        table.insert(meu.l, { tipo = x[3], nome = nome, ts = os.time({ year = ano, month = tonumber(mm), day = tonumber(dd), hour = tonumber(h), min = tonumber(m), sec = tonumber(s) }) })
      end
    end
  end
  gravar()
end
local lidoEm, resultado = -1e9, nil
function Pala.rivalAnotar(tipo, nome) -- "eles" nos mataram, "nos" matamos
  if not nome or Pala.meuChar(nome) then return end
  table.insert(meu.l, { tipo = tipo, nome = nome, ts = os.time() })
  while #meu.l > 500 do table.remove(meu.l, 1) end
  gravar()
  lidoEm = -1e9
end
local contar, abater = Pala.contarMorte, Pala.abateu
Pala.contarMorte = function(pk, ...) Pala.rivalAnotar("eles", pk) return contar(pk, ...) end
Pala.abateu = function(c, ...)
  local antes, nome = cfg.abates, c:getName()
  local r = abater(c, ...)
  if cfg.abates ~= antes then Pala.rivalAnotar("nos", nome) end
  return r
end

-- { ultimos = {..3}, algozes = {..3}, vitimas = {..3} }, cada um { nome, n, ts }
function Pala.rivais()
  if resultado and now - lidoEm < 10000 then return resultado end
  lidoEm = now
  local brutos = {}
  for _, f in ipairs(g_resources.listDirectoryFiles(D, false, false)) do
    if f:find("^hist_.+%.json$") then
      local t = D .. "/" .. f == MEU and meu or ler(D .. "/" .. f)
      for _, x in ipairs(t and t.l or {}) do if type(x.nome) == "string" and tonumber(x.ts) then table.insert(brutos, x) end end
    end
  end
  table.sort(brutos, function(a, b) return a.ts < b.ts end)
  local eles, nos = {}, {}
  for _, x in ipairs(brutos) do
    local m = x.tipo == "eles" and eles or nos
    local k = x.nome:lower()
    local e = m[k]
    if not e then m[k] = { nome = x.nome, n = 1, ts = x.ts }
    else
      if x.tipo == "eles" or x.ts - e.ts > 60 then e.n = e.n + 1 end -- a nave toda anota o mesmo abate: dentro de 1 min e um so
      e.ts = x.ts
    end
  end
  local function top(m, campo)
    local l = {}
    for _, e in pairs(m) do table.insert(l, e) end
    table.sort(l, function(a, b) if a[campo] ~= b[campo] then return a[campo] > b[campo] end if a.ts ~= b.ts then return a.ts > b.ts end return a.nome < b.nome end)
    return { l[1], l[2], l[3] }
  end
  resultado = { ultimos = top(eles, "ts"), algozes = top(eles, "n"), vitimas = top(nos, "n") }
  return resultado
end
function Pala.rivalTempo(ts)
  local s = math.max(0, os.time() - ts)
  if s < 3600 then return math.max(1, math.floor(s / 60)) .. "m" elseif s < 86400 then return math.floor(s / 3600) .. "h" end
  return math.floor(s / 86400) .. "d"
end
if cfg.rivaisHud == nil then cfg.rivaisHud = true end
