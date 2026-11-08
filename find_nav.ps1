$root = 'C:\Users\Tech Haven\Documents\Desktop\Projects\shuk\apps\mobile\lib'
Get-ChildItem -Recurse -Path $root -Filter *.dart | ForEach-Object { $c = Get-Content -Raw -Path $_.FullName; if ($c -match 'ShukCurvedNavBar') { Write-Output $_.FullName } }
