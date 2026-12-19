# Publicar uma versão

Este roteiro serve para preparar uma versão do Arruma PC sem misturar arquivos locais, backups históricos ou documentação de desenvolvimento no pacote distribuído.

## 1. Preparar a versão

1. Atualize `ArrumaPC/version.json` com a versão que será publicada, por exemplo `1.3.1`.
2. Atualize o título e a seção de novidades em `ArrumaPC/README.md`.
3. Revise os arquivos alterados e confirme que os módulos carregados em `ArrumaPC.ps1` existem.
4. Faça commit das alterações e envie o commit para o GitHub.
5. A tag deve ser criada a partir desse commit, e seu nome deve corresponder à versão interna: `v1.3.1`.

**Regra obrigatória:** tag, `version.json` do código marcado e `version.json` dentro do ZIP precisam informar exatamente a mesma versão.

## 2. Gerar o pacote e o SHA-256

Abra o PowerShell na raiz do repositório e execute:

```powershell
$programa = Join-Path (Get-Location) 'ArrumaPC'
$publicar = Join-Path $programa 'publicar'
New-Item -ItemType Directory -Path $publicar -Force | Out-Null

$versao = [string](Get-Content (Join-Path $programa 'version.json') -Raw | ConvertFrom-Json).versao
if ($versao -notmatch '^\d+\.\d+\.\d+$') {
    throw "Versão inválida em version.json: $versao"
}

$zip = Join-Path $publicar 'ArrumaPC.zip'
$sha = Join-Path $publicar 'ArrumaPC.zip.sha256'

# Os caminhos relativos garantem que os arquivos fiquem na raiz do ZIP.
Push-Location $programa
try {
    Compress-Archive -Path @(
        'ArrumaPC.bat',
        'ArrumaPC.ps1',
        'Atualizador.ps1',
        'Instalar.bat',
        'Desinstalar.bat',
        'README.md',
        'config.json',
        'version.json',
        'modulos',
        'ajuda'
    ) -DestinationPath $zip -Force
}
finally {
    Pop-Location
}

# Valida a versão que realmente foi colocada dentro do ZIP.
$validacao = Join-Path $env:TEMP ('ArrumaPC-validacao-' + [guid]::NewGuid().ToString('N'))
try {
    Expand-Archive -LiteralPath $zip -DestinationPath $validacao -Force
    $versaoZip = [string](Get-Content (Join-Path $validacao 'version.json') -Raw | ConvertFrom-Json).versao
    if ($versaoZip -ne $versao) {
        throw "Divergência: version.json = $versao; ZIP = $versaoZip"
    }

    $hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
    [IO.File]::WriteAllText($sha, $hash, [Text.Encoding]::ASCII)

    # Confere o arquivo gerado.
    $hashFinal = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
    if ($hashFinal -ne $hash) {
        throw 'O SHA-256 do pacote não confere.'
    }

    Write-Host "Pacote validado: versão $versao"
    Write-Host "ZIP: $zip"
    Write-Host "SHA-256: $hash"
}
finally {
    if (Test-Path -LiteralPath $validacao) {
        Remove-Item -LiteralPath $validacao -Recurse -Force
    }
}
```

O pacote inclui apenas os arquivos usados pelo aplicativo. Não inclua `config.local.json`, logs, quarentena, pastas temporárias ou backups antigos.

## 3. Conferir tag e Release

Antes de publicar:

- Confirme que a tag `v$versao` aponta para o commit que contém o `version.json` atualizado.
- Confira que o `version.json` dentro do ZIP corresponde à tag.
- Confira o SHA-256 do ZIP e o conteúdo do arquivo `.sha256`.
- Abra o ZIP e verifique se existem `ArrumaPC.ps1`, `ArrumaPC.bat`, `Atualizador.ps1`, `config.json`, `version.json` e a pasta `modulos`.
- Revise se o README da versão descreve apenas recursos presentes naquele pacote.

No GitHub:

1. Abra **Releases → Draft a new release**.
2. Selecione a tag correspondente à versão.
3. Use um título como `Arruma PC v1.3.1`.
4. Escreva as novidades, correções, avisos de compatibilidade e instruções de instalação.
5. Renomeie os arquivos gerados para `ArrumaPC-$versao.zip` e `ArrumaPC-$versao.zip.sha256`; o conteúdo do `.sha256` continua sendo o hash do ZIP.
6. Anexe os dois arquivos com esses nomes versionados.
7. Publique e abra a página pública da Release para conferir os anexos.

## 4. Conferência depois da publicação

A API de Releases deve mostrar os dois anexos. Baixe-os novamente e calcule o SHA-256 do ZIP baixado:

```powershell
Get-FileHash .\ArrumaPC.zip -Algorithm SHA256
Get-Content .\ArrumaPC.zip.sha256
```

Os valores precisam ser idênticos. Em seguida, confira a versão interna do pacote baixado.

## 5. Caso identificado na v1.3.0

A Release `v1.3.0` foi publicada, mas a tag aponta para um commit cujo `ArrumaPC/version.json` ainda contém `1.2.0`. O pacote ZIP anexado precisa ser inspecionado separadamente para confirmar sua versão interna.

Não publique outra versão reutilizando a tag antiga sem antes decidir como corrigir o histórico de distribuição. Para uma correção segura, prefira uma nova versão/tag, com commit, ZIP e checksum gerados a partir do mesmo conteúdo validado.

---

**Princípio:** uma versão só está pronta quando o código marcado, o pacote distribuído e o checksum contam a mesma história.
