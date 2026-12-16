# Drží herní PC vzhůru po dobu práce přes SSH: SetThreadExecutionState(ES_CONTINUOUS | ES_SYSTEM_REQUIRED),
# stejně jako přehrávač videa. Platí, dokud skript běží. Skončí sám po zadaných minutách, nebo když spadne
# SSH spojení, které ho pustilo. Displej může zhasnout, systém neusne.
param([int]$Minut = 90)
Add-Type -Namespace Pravo -Name Spanek -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags);'
[void][Pravo.Spanek]::SetThreadExecutionState([uint32]2147483649)
Write-Output "PC drzim vzhuru $Minut minut"
$konec = (Get-Date).AddMinutes($Minut)
while ((Get-Date) -lt $konec) { Start-Sleep -Seconds 30; [void][Pravo.Spanek]::SetThreadExecutionState([uint32]2147483649) }
[void][Pravo.Spanek]::SetThreadExecutionState([uint32]2147483648)
