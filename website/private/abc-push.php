<?php
declare(strict_types=1);
// PHP 8 + ext-curl. Đặt tệp ngoài webroot. Chỉ gọi từ máy chủ.
function abcPushRequest(string $route, array $payload): bool
{
    $key = getenv('ABC_PUSH_ADMIN_KEY');
    if (!is_string($key) || !preg_match('/\A[a-f0-9]{64}\z/', $key) || !function_exists('curl_init')) {
        error_log('ABC Trips: missing server configuration or cURL');
        return false;
    }
    if (!in_array($route, ['/send', '/bookings/bind'], true)) return false;
    try {
        $ch = curl_init('http://127.0.0.1:8787/v1' . $route);
        if (!$ch) return false;
        curl_setopt_array($ch, [
            CURLOPT_POST => true,
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_CONNECTTIMEOUT_MS => 800,
            CURLOPT_TIMEOUT_MS => 4500,
            CURLOPT_FOLLOWLOCATION => false,
            CURLOPT_PROXY => '',
            CURLOPT_HTTPHEADER => [
                'Authorization: Bearer ' . $key,
                'Content-Type: application/json',
            ],
            CURLOPT_POSTFIELDS => json_encode($payload, JSON_THROW_ON_ERROR | JSON_UNESCAPED_UNICODE),
        ]);
        $text = curl_exec($ch);
        $code = curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $result = is_string($text) ? json_decode($text, true) : null;
        if ($code >= 200 && $code < 300 && ($result['ok'] ?? false) === true) return true;
        error_log("ABC Trips $route HTTP $code");
    } catch (Throwable $e) {
        error_log("ABC Trips $route unavailable");
    }
    return false;
}

function abcBindBooking(string $bookingId, mixed $ticket): bool
{
    if (!is_string($ticket) || !preg_match('/\A[a-f0-9]{64}\z/', $ticket)) return false;
    return abcPushRequest('/bookings/bind', compact('bookingId', 'ticket'));
}

function abcNotifyBooking(string $bookingId, string $title, string $body): bool
{
    $url = 'https://abc.vn/taxi.html?trip=' . rawurlencode($bookingId);
    return abcPushRequest('/send', compact('bookingId', 'title', 'body', 'url'));
}
