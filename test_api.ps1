#!/usr/bin/env pwsh
# Test script para verificar el endpoint de upload

Write-Host "=== Testing API Endpoint ===" -ForegroundColor Cyan
Write-Host ""

# 1. Test base URL
Write-Host "1. Testing base URL..." -ForegroundColor Yellow
try {
    $response = Invoke-WebRequest -Uri "https://lookappapi.onrender.com/" -Method GET -TimeoutSec 30
    Write-Host "   ✓ Base URL OK (Status: $($response.StatusCode))" -ForegroundColor Green
    Write-Host "   Response: $($response.Content)" -ForegroundColor Gray
} catch {
    Write-Host "   ✗ Base URL failed: $_" -ForegroundColor Red
}

Write-Host ""

# 2. Test OPTIONS (CORS preflight)
Write-Host "2. Testing CORS preflight..." -ForegroundColor Yellow
try {
    $headers = @{
        "Origin" = "http://localhost:47834"
        "Access-Control-Request-Method" = "POST"
        "Access-Control-Request-Headers" = "content-type"
    }
    $response = Invoke-WebRequest -Uri "https://lookappapi.onrender.com/analyze/photo" -Method OPTIONS -Headers $headers -TimeoutSec 30
    Write-Host "   ✓ CORS preflight OK (Status: $($response.StatusCode))" -ForegroundColor Green
    $corsHeaders = $response.Headers["Access-Control-Allow-Origin"]
    Write-Host "   CORS Allow-Origin: $corsHeaders" -ForegroundColor Gray
} catch {
    Write-Host "   ✗ CORS preflight failed: $_" -ForegroundColor Red
    Write-Host "   This means the server might not allow requests from web browsers" -ForegroundColor Yellow
}

Write-Host ""

# 3. Test POST without file (to see error message)
Write-Host "3. Testing POST without file (expect 400 error)..." -ForegroundColor Yellow
try {
    $response = Invoke-WebRequest -Uri "https://lookappapi.onrender.com/analyze/photo" -Method POST -TimeoutSec 45
    Write-Host "   Response: $($response.Content)" -ForegroundColor Gray
} catch {
    $statusCode = $_.Exception.Response.StatusCode.value__
    Write-Host "   Expected error (Status: $statusCode)" -ForegroundColor Yellow
    if ($_.Exception.Response) {
        $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
        $body = $reader.ReadToEnd()
        Write-Host "   Error message: $body" -ForegroundColor Gray
    }
}

Write-Host ""
Write-Host "=== Test Complete ===" -ForegroundColor Cyan
Write-Host ""
Write-Host "NOTES:" -ForegroundColor Yellow
Write-Host "- If base URL works but /analyze/photo times out, the endpoint might not exist yet" -ForegroundColor Gray
Write-Host "- If CORS fails, the server needs to add 'Access-Control-Allow-Origin: *' headers" -ForegroundColor Gray
Write-Host "- Render.com free tier sleeps after inactivity (first request can take 30-60s)" -ForegroundColor Gray
