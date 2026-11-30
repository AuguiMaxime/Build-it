<#
.SYNOPSIS
  Génère les captures de la galerie de design des bâtiments (Build-it).

.EXAMPLE
  # Toute la galerie (tous les bâtiments + les 4 orientations)
  .\tools\render_gallery.ps1

.EXAMPLE
  # Gros plan de quelques bâtiments, dans leurs 4 orientations
  .\tools\render_gallery.ps1 -Only carousel,restaurant,coaster

.EXAMPLE
  # Attractions à l'arrêt, zoom plus fort, Godot à un emplacement précis
  .\tools\render_gallery.ps1 -Only hotdog -Zoom 3 -Stopped -Godot "C:\Godot\Godot_v4.7.2-stable_win64_console.exe"

.NOTES
  Les images sont écrites dans gallery_out\ (ignoré par git).
  Chemin de Godot : paramètre -Godot, sinon variable d'environnement GODOT,
  sinon "godot" dans le PATH, sinon recherche dans quelques dossiers habituels.
#>
param(
	[string[]]$Only = @(),
	[double]$Zoom = 2.0,
	[switch]$Stopped,
	[string]$Godot = "",
	[switch]$NoOpen
)

$ErrorActionPreference = "Stop"
# Affiche correctement les accents écrits par Godot
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$root = Split-Path -Parent $PSScriptRoot

function Find-Godot {
	if ($Godot -and (Test-Path $Godot)) {
		# Un dossier a été donné : on cherche l'exécutable de Godot dedans
		if (Test-Path $Godot -PathType Container) {
			$found = Get-ChildItem -Path $Godot -Recurse -Depth 2 -Filter "*.exe" -ErrorAction SilentlyContinue |
				Where-Object { $_.Name -like "*godot*" } |
				Sort-Object { $_.Name -notlike "*console*" }, Name -Descending | Select-Object -First 1
			if ($found) { return $found.FullName }
			throw "Aucun exécutable Godot trouvé dans $Godot"
		}
		return $Godot
	}
	if ($env:GODOT -and (Test-Path $env:GODOT)) { return $env:GODOT }
	$cmd = Get-Command godot -ErrorAction SilentlyContinue
	if ($cmd) { return $cmd.Source }
	$dirs = @("$env:USERPROFILE\Desktop", "$env:USERPROFILE\Downloads", "$env:USERPROFILE\Documents",
		"C:\Godot", "D:\Godot", "C:\Program Files\Godot", "$env:LOCALAPPDATA\Programs")
	foreach ($d in $dirs) {
		if (-not (Test-Path $d)) { continue }
		$exe = Get-ChildItem -Path $d -Recurse -Depth 2 -Filter "*odot*.exe" -ErrorAction SilentlyContinue |
			Sort-Object { $_.Name -notlike "*console*" }, Name -Descending | Select-Object -First 1
		if ($exe) { return $exe.FullName }
	}
	throw "Godot introuvable. Passe -Godot 'C:\chemin\Godot_v4.7.2-stable_win64_console.exe' ou définis `$env:GODOT."
}

$exe = Find-Godot
$out = Join-Path $root "gallery_out"
if ($Only.Count -gt 0) {
	# Un sous-dossier par série de gros plans pour ne pas tout mélanger
	$out = Join-Path $out ("gros_plans")
}
$args = @("--path", $root, "res://tests/gallery.tscn", "--", "--out=$out", "--zoom=$Zoom")
if ($Only.Count -gt 0) { $args += "--only=" + ($Only -join ",") }
if ($Stopped) { $args += "--stopped" }

Write-Host "Godot : $exe" -ForegroundColor DarkGray
Write-Host "Rendu de la galerie..." -ForegroundColor Cyan
& $exe @args | Where-Object { $_ -match "png|Captures|ERROR|Bâtiment inconnu" } | ForEach-Object { Write-Host $_ }

Write-Host "Terminé : $out" -ForegroundColor Green
if (-not $NoOpen) { Invoke-Item $out }
