param(
    [string]$InitialDirectory = ""
)

Add-Type -AssemblyName System.Windows.Forms

$dialog = New-Object System.Windows.Forms.OpenFileDialog
$dialog.Title = "Select Input File"
$dialog.Filter = "Data Files (*.h5;*.hdf5;*.jld2;*.npy)|*.h5;*.hdf5;*.jld2;*.npy|All Files (*.*)|*.*"

if ($InitialDirectory -ne "") {
    $dialog.InitialDirectory = $InitialDirectory
}

if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
    Write-Output $dialog.FileName
}
