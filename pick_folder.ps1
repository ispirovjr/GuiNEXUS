param(
    [string]$InitialDirectory = ""
)

Add-Type -AssemblyName System.Windows.Forms

$dialog = New-Object System.Windows.Forms.FolderBrowserDialog
$dialog.Description = "Select Output Folder"
$dialog.RootFolder = [System.Environment+SpecialFolder]::MyComputer

if ($InitialDirectory -ne "") {
    $dialog.SelectedPath = $InitialDirectory
}

if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
    Write-Output $dialog.SelectedPath
}
