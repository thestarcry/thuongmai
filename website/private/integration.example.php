<?php
declare(strict_types=1);
require_once __DIR__ . '/abc-push.php';

// Gọi sau khi lưu chuyến THÀNH CÔNG trong lienhe_taxi.php.
// $id lấy từ bản ghi vừa tạo, không lấy từ POST, query hoặc trường ẩn.
// Ví dụ: onNewTaxiBooking((string)$savedTripId, $_POST);
function onNewTaxiBooking(string $id, array $form): void
{
    $bookingId = 'TX_' . $id;
    if (abcBindBooking($bookingId, $form['abc_push_ticket'] ?? null)) {
        abcNotifyBooking($bookingId, 'ABC Trips', 'Đã nhận yêu cầu đặt xe. Chúng tôi sẽ sớm liên hệ.');
    }
}

// Gọi từ backend điều phối sau khi kiểm tra quyền và lưu thay đổi trạng thái.
// Không gọi hàm này trực tiếp theo yêu cầu từ trình duyệt.
function onTaxiArrived(string $id): bool
{
    return abcNotifyBooking('TX_' . $id, 'Xe đã tới', 'Vui lòng kiểm tra điểm đón và liên hệ tài xế.');
}
