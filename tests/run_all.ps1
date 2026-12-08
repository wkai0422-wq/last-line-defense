# 一键运行全部测试。用法：pwsh -File F:\Godot\tests\run_all.ps1
$ErrorActionPreference = "Stop"
$proj = "F:\Godot"
$failed = 0

Write-Host "=== 重建类缓存 ===" -ForegroundColor Cyan
& godot_console --headless --editor --quit --path $proj 2>&1 | Out-Null

function Run-Logic {
    param([string]$Label)
    Write-Host ""
    Write-Host "=== $Label ===" -ForegroundColor Cyan
    $out = & godot_console --headless --path $proj --script res://tests/run_tests.gd 2>&1 | Out-String
    $out -split "`n" | Where-Object { $_ -match "PASS|FAIL|====" } | ForEach-Object { Write-Host $_ }
    if ($out -match "(?m)^\s+FAIL\s") { $script:failed++ }
}

function Run-Scene {
    param([string]$Scene, [string]$Label)
    Write-Host ""
    Write-Host "=== $Label ===" -ForegroundColor Cyan
    $out = & godot_console --headless --path $proj $Scene 2>&1 | Out-String
    $out -split "`n" | Where-Object { $_ -match "PASS|FAIL|====|参考" } | ForEach-Object { Write-Host $_ }
    if ($out -match "(?m)^\s+FAIL\s") { $script:failed++ }
}

Run-Logic "逻辑层（金币/装备/升级卡/经验）"
Run-Scene "res://tests/wave_test.tscn" "波次状态机"
Run-Scene "res://tests/shop_test.tscn" "商店流程"
Run-Scene "res://tests/combat_test.tscn" "战斗数值联动"
Run-Scene "res://tests/elite_boss_test.tscn" "精英与Boss"
Run-Scene "res://tests/levelup_test.tscn" "击杀升级链路"
Run-Scene "res://tests/damage_test.tscn" "受击链路"
Run-Scene "res://tests/audio_test.tscn" "音效与屏幕反馈"
Run-Scene "res://tests/ui_test.tscn" "UI组件（浮动文字/横幅/HUD）"
Run-Scene "res://tests/content_test.tscn" "内容扩充（敌人原型/20张升级卡/装备词条）"
Run-Scene "res://tests/delivery_acceptance_test.tscn" "v3 交付验收（金币/取消/清场/快怪/Boss）"
Run-Scene "res://tests/smoke_test.tscn" "无头冒烟（真实主场景400帧）"
Run-Scene "res://tests/meta_test.tscn" "局外成长与存档（记忆点/永久升级/主菜单）"
Run-Scene "res://tests/settlement_test.tscn" "结算与重开（B1–B3）"
Run-Scene "res://tests/guided_test.tscn" "首局引导（A1–A6）"
Run-Scene "res://tests/guided_flow_test.tscn" "首局引导端到端（A2–A6 真实场景）"
Run-Scene "res://tests/element_test.tscn" "元素/射程/散射/反弹"
Run-Scene "res://tests/build_test.tscn" "角色/羁绊/道具数据层"
Run-Scene "res://tests/relic_drop_test.tscn" "局内道具掉落与拾取"
Run-Scene "res://tests/summon_aura_test.tscn" "召唤物与光环实体"
# 整局自动验收：跑完一整局（约 5 分钟游戏内时间），按硬性规则判定成长系统是否真的运转。
$env:AUTOPLAY = "1"
Run-Scene "res://tests/e2e_test.tscn" "整局自动验收（AUTOPLAY 全流程）"
Remove-Item Env:\AUTOPLAY -ErrorAction SilentlyContinue

Write-Host ""
if ($failed -eq 0) {
    Write-Host "*** 全部测试通过 ***" -ForegroundColor Green
    exit 0
} else {
    Write-Host "*** 有 $failed 组测试失败 ***" -ForegroundColor Red
    exit 1
}
