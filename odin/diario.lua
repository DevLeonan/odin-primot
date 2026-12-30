-- DIARIO A DISTANCIA (30/12): o dono tem chars em mais de um computador, e so um deles pode ser olhado de perto. O char que guarda as boss coins deste PC
-- (nave/cofre.json, aceito pelo dono no menu) pode pedir as ultimas linhas do diario daqui, por mensagem privada. So leitura, e so estes arquivos
local PODE = { piloto = true, task = true, afk_log = true, cofre = true, quest = true, hunt = true, mortes = true, potar = true, bless = true, stamina = true }
local BASE = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/"
local pediEm, respondiEm = {}, -1e9
local function dono(nome)
  local ok, c = pcall(function() return json.decode(g_resources.readFileContents(BASE .. "cofre.json")) end)
  return ok and type(c) == "table" and c.para == nome
end
local function resumo() -- em uma linha: o que este char esta fazendo e quais hunts ele quer
  local l, r = {}, {}
  pcall(function()
    for i, h in ipairs(Pala.rankingHunts()) do if i <= 5 then r[#r + 1] = h.nome .. "=" .. math.floor((h.pontos or 0) * 100) / 100 .. (h.cheia and "x" or "") end end
  end)
  l[1] = lvl() .. " " .. (Pala.naveMC() and "MC" or "lider") .. " nave" .. (Pala.grupoTamanho and Pala.grupoTamanho() or 1) .. "/" .. (Pala.grupoNave and (Pala.grupoNave()) or 1)
  l[2] = "agora " .. tostring(storage._configs.cavebot_configs.selected)
  l[3] = "auto " .. tostring(cfg.autoCave) .. " task " .. tostring(cfg.modoTask) .. " foco " .. tostring(cfg.focoHunt)
  l[4] = "diaria " .. tostring(Pala.diariaHunt and Pala.diariaHunt()) .. " longa " .. tostring(Pala.taskLonga and Pala.taskLonga())
  l[5] = table.concat(r, " ")
  return table.concat(l, "; ")
end
function Pala.diarioPedir(nome, arq, n) -- ordem remota no PC que pede
  pediEm[nome] = now
  Pala.partyMandar("L", "pede;" .. tostring(arq or "piloto") .. ";" .. math.min(12, tonumber(n) or 8), { para = nome, ttl = 40000, sempre = true })
end
function Pala.diarioOuvir(nome, s)
  if type(s) ~= "string" or #s > 250 or Pala.meuChar(nome) then return end
  local arq, n = s:match("^pede;([%a_]+);(%d+)$")
  if arq then
    if not PODE[arq] or not dono(nome) or now - respondiEm < 20000 then return end
    respondiEm = now
    local l = {}
    if arq == "hunt" then l[1] = resumo() local ok, p = pcall(Pala.huntPorque) l[2] = tostring(p) else
      local ok, t = pcall(function() return g_resources.readFileContents(OdinPasta .. "/" .. arq .. ".txt") end)
      for x in (ok and type(t) == "string" and t:sub(-6000) or ""):gmatch("[^\r\n]+") do l[#l + 1] = x end
    end
    local de = math.max(1, #l - math.min(12, tonumber(n)) + 1)
    for i = de, #l do Pala.partyMandar("L", "r;" .. arq .. ";" .. l[i]:gsub("[\128-\255]", "?"):sub(1, 200), { para = nome, ttl = 90000, sempre = true }) end
    return
  end
  local a, t = s:match("^r;([%a_]+);(.*)$")
  if a and PODE[a] and now - (pediEm[nome] or -1e9) < 180000 then Pala.arquivo("de_fora.txt", nome .. " " .. a .. ": " .. t) end
end
