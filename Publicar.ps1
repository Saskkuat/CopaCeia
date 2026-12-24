# Windows PowerShell 5.1 ou PowerShell 7
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$repo = 'Saskkuat/CopaCeia'
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Invoke-Checked {
    param([string]$Exe, [string[]]$Arguments)
    & $Exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Falha em $Exe $($Arguments[0]). Veja a mensagem acima." }
}
function Read-Names([string]$Label) {
    $raw = Read-Host "$Label (separe por virgula)"
    $raw.Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ } | Select-Object -Unique
}
function ConvertTo-SqlArray([string[]]$Names) {
    $items = foreach ($n in $Names) { "'" + $n.Replace("'","''") + "'" }
    "array[$($items -join ',')]::text[]"
}
function New-Invitation([string]$Name) {
    [pscustomobject]@{Eleitor=$Name;Token=[guid]::NewGuid().ToString()}
}
function New-Setup([string]$Folder) {
    $names = @(Read-Names 'Nomes dos candidatos')
    if (!$names.Count) { throw 'Informe os candidatos.' }
    $memory = @(Read-Names 'Homenagem em memoria, opcional')
    $kids = @(Read-Names 'Criancas, opcional')
    $count = Read-Host 'Quantidade de eleitores (Enter = um por candidato)'
    $people = if (!$count) {
        foreach ($n in $names) { New-Invitation $n }
    } else {
        if ($count -notmatch '^[1-9][0-9]{0,3}$') { throw 'Quantidade invalida.' }
        foreach ($i in 1..([int]$count)) { New-Invitation "Eleitor $i" }
    }
    $end = Read-Host 'Fim em Brasilia (Enter = 2026-12-24 20:00)'
    if (!$end) { $end='2026-12-24 20:00' }
    $end = [datetime]::ParseExact($end,'yyyy-MM-dd HH:mm',[cultureinfo]::InvariantCulture).ToString('yyyy-MM-dd HH:mm')
    $sha = [Security.Cryptography.SHA256]::Create()
    $rows = foreach ($p in $people) {
        $hash = [BitConverter]::ToString($sha.ComputeHash($utf8.GetBytes($p.Token))).Replace('-','')
        "(decode('$hash','hex'))"
    }
    $sha.Dispose()
    $sql = @"
begin;
set local standard_conforming_strings=on;
$(Get-Content setup.sql -Raw -Encoding UTF8)
$(Get-Content admin.private.sql -Raw -Encoding UTF8)
update ceia.evento set nomes=$(ConvertTo-SqlArray $names),
memoria=$(ConvertTo-SqlArray $memory), criancas=$(ConvertTo-SqlArray $kids),
fim='$end-03' where id=1;
insert into ceia.acesso(chave) values $($rows -join ',');
commit;
"@
    $people | Export-Csv "$Folder/eleitores.csv" -Encoding UTF8 -NoTypeInformation -Delimiter ';'
    [IO.File]::WriteAllText("$Folder/instalar.sql",$sql,$utf8)
}
function Get-Migration([string]$Folder) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $links = foreach ($p in (Import-Csv "$Folder/eleitores.csv" -Delimiter ';' -Encoding UTF8)) {
        $hash = [BitConverter]::ToString($sha.ComputeHash($utf8.GetBytes($p.Token))).Replace('-','')
        $name = $p.Eleitor.Replace("'","''")
        "update ceia.acesso set nome='$name' where not admin and nome is null and chave=decode('$hash','hex');"
    }
    $sha.Dispose()
    $base = Get-Content setup.sql -Raw -Encoding UTF8
    (Get-Content migrar.sql -Raw -Encoding UTF8).Replace('-- ESTRUTURA',$base).Replace('-- VINCULOS',($links -join [Environment]::NewLine))
}
function Get-CopaVersion {
    try {
        $reply = Invoke-RestMethod "$url/rest/v1/rpc/versao_ceia" -Method Post -Headers @{apikey=$key} -ContentType 'application/json' -Body '{}' -TimeoutSec 15
        return [int]$reply
    } catch {
        if ($_.Exception.Response.StatusCode -eq 404) { return 0 }
        throw
    }
}

if ($MyInvocation.InvocationName -eq '.') { return }
function Start-CopaPublish {
$origin = Invoke-Checked git @('remote','get-url','--push','origin')
$branch = Invoke-Checked git @('branch','--show-current')
if ($origin -ne "https://github.com/$repo.git" -or $branch -ne 'main') { throw 'Confira origin e a branch main.' }
if (Invoke-Checked git @('diff','--cached','--name-only')) { throw 'Ha arquivos preparados para commit. Revise-os antes de continuar.' }
gh auth status --hostname github.com
if ($LASTEXITCODE) { Invoke-Checked gh @('auth','login','--hostname','github.com','--web','--git-protocol','https','--scopes','workflow') }
function Invoke-RemoteGit([string[]]$Options) {
    Invoke-Checked git (@('-c','credential.helper=','-c','credential.helper=!gh auth git-credential') + $Options)
}
$info = (Invoke-Checked gh @('api',"repos/$repo")) | ConvertFrom-Json
if (!$info.permissions.admin) { throw 'Entre no gh com uma conta administradora do repositorio.' }
$remote = Invoke-RemoteGit @('ls-remote','origin','refs/heads/main')
if ($remote) {
    Invoke-RemoteGit @('fetch','origin','main')
    git merge-base --is-ancestor FETCH_HEAD HEAD
    if ($LASTEXITCODE) {
        $files = @(git ls-tree -r --name-only FETCH_HEAD)
        if (@($files | Where-Object { $_ -notin @('README.md','LICENSE','.gitignore') }).Count) {
            throw 'A main remota tem outros arquivos. Integre o historico antes de publicar.'
        }
        Write-Host 'Integrando arquivos iniciais do GitHub. Em conflitos prevalece a versao local.'
        Invoke-Checked git @('merge','--allow-unrelated-histories','--no-edit','-X','ours','FETCH_HEAD')
    }
}
$config = Get-Content wwwroot/appsettings.json -Raw | ConvertFrom-Json
$url = $config.Url
$key = $config.Key
if (!$url -or (Read-Host 'Trocar projeto Supabase? [s/N]') -eq 's') {
    Start-Process 'https://supabase.com/dashboard/projects'
    $url = (Read-Host 'Crie ou abra um projeto vazio. Cole a Project URL (https://xxxx.supabase.co)').Trim().TrimEnd('/')
    if ($url -match '^https://supabase\.com/dashboard/project/([a-z0-9]+)(?:/.*)?$') {
        $url = "https://$($Matches[1]).supabase.co"
    }
    $key = (Read-Host 'Em Project Settings > API Keys, copie e cole a Publishable key (sb_publishable_...)').Trim()
}
if ($url -notmatch '^https://[a-z0-9]+\.supabase\.co$' -or $key -cnotmatch '^sb_publishable_[A-Za-z0-9_-]+$') { throw 'URL ou chave publica invalida. Nunca use uma chave secreta.' }
$ref = ([uri]$url).Host.Split('.')[0]
$folder = "$PSScriptRoot/.private/$ref"
New-Item -ItemType Directory -Force -Path $folder | Out-Null
$versao = Get-CopaVersion
$novo = $versao -eq 0 -and !(Test-Path "$folder/instalar.sql")
if ($novo) {
    if (Test-Path "$folder/eleitores.csv") { throw 'CSV existente sem SQL. Preserve os tokens e revise a pasta privada.' }
    New-Setup $folder
}
if ($versao -lt 10) {
    Start-Process "https://supabase.com/dashboard/project/$ref/sql/new"
    if ($versao -ge 3) {
        $sql = "begin;`n" + (Get-Content setup.sql -Raw -Encoding UTF8) + "`ncommit;"
    } else {
        $sql = Get-Migration $folder
    }
    if ($novo) { $sql = [IO.File]::ReadAllText("$folder/instalar.sql",$utf8).Replace('commit;','') + [Environment]::NewLine + $sql.Substring(6) }
    Set-Clipboard -Value $sql
    Write-Host 'SQL copiado. Cole com Ctrl+V no SQL Editor do projeto, clique Run e aguarde Success antes de voltar aqui.'
    do {
        if ((Read-Host 'Enter para testar a conexao ou S para sair') -eq 's') { return }
    } until ((Get-CopaVersion) -ge 10)
}
Write-Host "Banco validado. Guarde em privado: $folder/eleitores.csv"
[IO.File]::WriteAllText("$PSScriptRoot/wwwroot/appsettings.json",(@{Url=$url;Key=$key}|ConvertTo-Json),$utf8)
$efeitos = @{
    risadas = 'music-3.5s-ba95a1b09fd0.wav'
    suspense = 'music-3.5s-83eb9568695c.wav'
    grilos = 'music-3.5s-14661dd81e30.wav'
}
foreach ($nome in $efeitos.Keys) {
    $arquivo = Join-Path "$HOME/Downloads" $efeitos[$nome]
    $destino = "wwwroot/audio/$nome.wav"
    if ((Test-Path -LiteralPath $arquivo) -and (Get-Item -LiteralPath $arquivo).Length -eq 672044) {
        Copy-Item -LiteralPath $arquivo -Destination $destino
        Invoke-Checked git @('add','--',$destino)
    } elseif (!(Test-Path $destino)) { Write-Warning "Efeito opcional ausente: $nome" }
}
Invoke-Checked git @('add','--','wwwroot/appsettings.json')
if (git diff --cached --name-only) { Invoke-Checked git @('commit','-m','Configura conexao publica do Supabase') }
if (!$info.has_pages) {
    Invoke-Checked gh @('api','--silent','-X','POST',"repos/$repo/pages",'-f','build_type=workflow')
} elseif ((Invoke-Checked gh @('api',"repos/$repo/pages",'--jq','.build_type')) -ne 'workflow') {
    Invoke-Checked gh @('api','--silent','-X','PUT',"repos/$repo/pages",'-f','build_type=workflow')
}
$sha = git rev-parse HEAD
Invoke-RemoteGit @('push','-u','origin','main')
if ($remote -and $remote.StartsWith($sha)) { Invoke-Checked gh @('workflow','run','pages.yml','--repo',$repo,'--ref','main') }
Write-Host "Aguardando https://github.com/$repo/actions ..."
foreach ($i in 1..18) {
    Start-Sleep 5
    $run = gh run list --repo $repo --workflow pages.yml --commit $sha --limit 1 --json databaseId --jq '.[0].databaseId // empty'
    if ($run) {
        Invoke-Checked gh @('run','watch',"$run",'--repo',$repo,'--exit-status')
        Start-Process 'https://saskkuat.github.io/CopaCeia/'
        return
    }
}
Write-Host "Verifique a publicacao em https://github.com/$repo/actions"
}

# A excecao vale apenas para esta pasta e os processos da publicacao.
$oldCount = $env:GIT_CONFIG_COUNT
$index = [int]$oldCount
$keyVar = "GIT_CONFIG_KEY_$index"
$valueVar = "GIT_CONFIG_VALUE_$index"
$oldKey = [Environment]::GetEnvironmentVariable($keyVar)
$oldValue = [Environment]::GetEnvironmentVariable($valueVar)
try {
    [Environment]::SetEnvironmentVariable($keyVar,'safe.directory')
    [Environment]::SetEnvironmentVariable($valueVar,$PSScriptRoot.Replace('\','/'))
    $env:GIT_CONFIG_COUNT = $index + 1
    Start-CopaPublish
} finally {
    $env:GIT_CONFIG_COUNT = $oldCount
    [Environment]::SetEnvironmentVariable($keyVar,$oldKey)
    [Environment]::SetEnvironmentVariable($valueVar,$oldValue)
}
