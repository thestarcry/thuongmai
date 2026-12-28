<?php
/**
 * ABC Trips 1.1.0 • Gửi thông báo chung trực tiếp qua FCM HTTP v1.
 * Tương thích cú pháp PHP 5.6+, cần curl, openssl, json, session.
 * CLI: php abc-thong-bao.php test | check | send "Tiêu đề" "Nội dung"
 * Web: chỉ HTTPS, POST có mật khẩu và CSRF. GET không gửi tin.
 * Đặt firebase-admin.json và admin.hash ngoài webroot. Xem hướng dẫn.
 */
ini_set('display_errors', '0');
const ABC_MAIN = 'abc_trips_public_v1';
const ABC_TEST = 'abc_trips_test_v1';
const ABC_HOME = 'https://abc.vn/taxi.html';
const ABC_TITLE = 'ABC Trips';
const ABC_BODY = 'ABC Trips vừa có thông tin mới. Chạm để mở ứng dụng.';
const ABC_TOKEN_ENDPOINT = 'https://oauth2.googleapis.com/token';

function abcDir() {
    $d = getenv('ABC_PRIVATE_DIR');
    if (!$d) $d = dirname(__DIR__) . '/abc-trips-private';
    $dir = realpath($d);
    if (!$dir || !is_dir($dir)) throw new Exception('Chưa có thư mục abc-trips-private.');
    $webroot = !empty($_SERVER['DOCUMENT_ROOT']) ? realpath($_SERVER['DOCUMENT_ROOT']) : realpath(__DIR__);
    if ($webroot && strpos($dir . DIRECTORY_SEPARATOR, $webroot . DIRECTORY_SEPARATOR) === 0) {
        throw new Exception('Cần chuyển thư mục riêng ra ngoài webroot.');
    }
    return $dir;
}
function abcRead($name) {
    $file = abcDir() . '/' . $name;
    if (!is_file($file) || !is_readable($file) || is_link($file) || filesize($file) > 65536)
        throw new Exception('Kiểm tra tệp riêng ' . $name . ' và quyền đọc.');
    return trim(file_get_contents($file));
}
function abcRandom() {
    $strong = false;
    $bytes = openssl_random_pseudo_bytes(32, $strong);
    if (!$bytes || !$strong) throw new Exception('Thiếu bộ tạo số ngẫu nhiên an toàn.');
    return bin2hex($bytes);
}
function abc64($v) {return rtrim(strtr(base64_encode($v), '+/', '-_'), '=');}
function abcJson($v) {
    $s = json_encode($v, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
    if ($s === false) throw new Exception('Nội dung cần dùng UTF-8.');
    return $s;
}
function abcClean($v, $max) {
    if (!is_string($v) || !preg_match('//u', $v) || preg_match('/[\x00-\x1F\x7F]/', $v)) throw new Exception('Vui lòng dùng một dòng chữ UTF-8.');
    $v = trim($v);
    if ($v === '' || preg_match_all('/./us', $v, $matches) > $max) throw new Exception('Nội dung trống hoặc quá ' . $max . ' ký tự.');
    return $v;
}
function abcPayload($mode, $title, $body, $url) {
    if (!in_array($mode, array('check','test','send'), true)) throw new Exception('Chế độ gửi chưa đúng.');
    if (!in_array($url, array(ABC_HOME, 'https://abc.vn/dat-xe-taxi.html'), true)) throw new Exception('Đường dẫn không hợp lệ.');
    $msg = array(
        'topic' => $mode === 'send' ? ABC_MAIN : ABC_TEST,
        'notification' => array('title'=>abcClean($title,80),'body'=>abcClean($body,240)),
        'data' => array('url'=>$url),
        'android' => array('priority'=>'HIGH','ttl'=>'3600s',
            'notification'=>array('channel_id'=>'trips_high','icon'=>'ic_stat_taxi','sound'=>'default','color'=>'#102D53')),
        'apns' => array('headers'=>array('apns-priority'=>'10','apns-push-type'=>'alert','apns-expiration'=>(string)(time()+3600)),
            'payload'=>array('aps'=>array('sound'=>'default')))
    );
    if (strlen(abcJson($msg)) > 2000) throw new Exception('Hãy rút ngắn nội dung.');
    return array('validate_only'=>$mode==='check','message'=>$msg);
}
function abcPost($url,$headers,$data) {
    if (!function_exists('curl_init')) throw new Exception('Máy chủ chưa bật PHP cURL.');
    $ch = curl_init($url);
    curl_setopt_array($ch,array(
        CURLOPT_RETURNTRANSFER=>true, CURLOPT_POST=>true, CURLOPT_POSTFIELDS=>$data,
        CURLOPT_HTTPHEADER=>$headers, CURLOPT_FOLLOWLOCATION=>false,
        CURLOPT_SSL_VERIFYPEER=>true, CURLOPT_SSL_VERIFYHOST=>2,
        CURLOPT_CONNECTTIMEOUT=>7, CURLOPT_TIMEOUT=>22
    ));
    $raw=curl_exec($ch); $err=curl_errno($ch);
    $status=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE); curl_close($ch);
    if ($raw===false) throw new Exception('cURL ' . $err . ' · Kiểm tra mạng, TLS và chứng thư CA trên hosting. Xác minh trạng thái trước khi gửi lại.');
    $result=json_decode($raw,true);
    if ($status<200 || $status>=300 || !is_array($result)) {
        $part=$url===ABC_TOKEN_ENDPOINT?'OAuth':'FCM';
        $code=isset($result['error']['status'])?$result['error']['status']:'';
        if (!is_string($code) || !preg_match('/^[A-Z_]+$/D',$code)) $code='';
        throw new Exception($part . ' HTTP ' . $status . ' ' . $code . ' · Kiểm tra khóa, giờ máy chủ, Project ID, quyền gửi và FCM API.');
    }
    return $result;
}
function abcSign($creds,$now) {
    $header=abc64(abcJson(array('alg'=>'RS256','typ'=>'JWT')));
    $claims=abc64(abcJson(array(
        'iss'=>$creds['client_email'],'scope'=>'https://www.googleapis.com/auth/firebase.messaging',
        'aud'=>ABC_TOKEN_ENDPOINT,'iat'=>$now,'exp'=>$now+1800
    )));
    $unsigned=$header.'.'.$claims;
    if (!openssl_sign($unsigned,$sig,$creds['private_key'],OPENSSL_ALGO_SHA256)) throw new Exception('Không ký được yêu cầu. Kiểm tra khóa JSON và OpenSSL.');
    return $unsigned.'.'.abc64($sig);
}
function abcDeliver($mode,$title,$body,$url) {
    $payload=abcPayload($mode,$title,$body,$url);
    $c=json_decode(abcRead('firebase-admin.json'),true);
    if (empty($c['private_key']) || empty($c['client_email']) || empty($c['project_id']) ||
        !isset($c['type']) || $c['type']!=='service_account' || !preg_match('/^[a-z0-9-]+$/D',$c['project_id'])) throw new Exception('Cần JSON tài khoản dịch vụ Firebase của đúng dự án.');
    $auth=abcPost(ABC_TOKEN_ENDPOINT,array('Content-Type: application/x-www-form-urlencoded'),
        http_build_query(array('grant_type'=>'urn:ietf:params:oauth:grant-type:jwt-bearer','assertion'=>abcSign($c,time()))));
    if (empty($auth['access_token'])) throw new Exception('OAuth không cấp mã gửi.');
    $res=abcPost('https://fcm.googleapis.com/v1/projects/'.$c['project_id'].'/messages:send',
        array('Content-Type: application/json; charset=utf-8','Authorization: Bearer '.$auth['access_token']),abcJson($payload));
    if ($mode==='check') return 'FCM đã xác thực yêu cầu thử. Chưa gửi thông báo.';
    if (empty($res['name'])) throw new Exception('Chưa thấy mã tiếp nhận. Hãy kiểm tra trước khi gửi lại.');
    return 'FCM đã tiếp nhận tin cho '.($mode==='test'?'nhóm máy thử':'nhóm chung').' · '.$res['name'];
}
function abcEscape($v) {return htmlspecialchars($v,ENT_QUOTES,'UTF-8');}
function abcField($key) {return isset($_POST[$key]) && is_string($_POST[$key])?$_POST[$key]:'';}
function abcAdmin($pass) {
    $hash=getenv('ABC_PUSH_PASSWORD_HASH');
    if (!$hash) $hash=abcRead('admin.hash');
    if (strlen($pass)<14 || strlen($pass)>72 || !password_verify($pass,$hash)) {
        usleep(600000);
        throw new Exception('Mật khẩu không hợp lệ.');
    }
}
function abcCli($args) {
    $mode=isset($args[1])?$args[1]:'help';
    if ($mode==='init') {
        $path=abcDir().'/admin.hash';
        $pass=abcRandom();
        $hash=password_hash($pass,PASSWORD_BCRYPT);
        if (!$hash) throw new Exception('Không tạo được mật khẩu.');
        umask(0077);
        $f=@fopen($path,'x');
        if (!$f) throw new Exception('Đã có admin.hash hoặc không có quyền ghi.');
        $ok=fwrite($f,$hash);fclose($f);
        if ($ok!==strlen($hash)) throw new Exception('Không lưu được admin.hash.');
        echo "Lưu mật khẩu trang quản trị vào kho riêng ngay bây giờ. Chỉ hiện một lần.\n".$pass."\n";
        return;
    }
    if (!in_array($mode,array('send','check','test'),true)) {
        echo "php abc-thong-bao.php init | check | test | send [\"Tiêu đề\" \"Nội dung\"]\n";
        return;
    }
    echo abcDeliver($mode,isset($args[2])?$args[2]:ABC_TITLE,isset($args[3])?$args[3]:ABC_BODY,ABC_HOME)."\n";
}
// Cho phép hệ thống quản trị gọi abcDeliver() bằng cách include, không chạy giao diện.
if (defined('ABC_PUSH_INCLUDE_ONLY') && ABC_PUSH_INCLUDE_ONLY) return;
if (PHP_SAPI==='cli') {
    try {abcCli($argv);} catch(Exception $e) {fwrite(STDERR,$e->getMessage()."\n");exit(1);}
    exit;
}
header('Content-Type: text/html; charset=UTF-8');
header('Cache-Control: no-store, private');
header('X-Frame-Options: DENY');
header('X-Content-Type-Options: nosniff');
header("Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'");
header('Referrer-Policy: no-referrer');
header('X-Robots-Tag: noindex, nofollow');
if (empty($_SERVER['HTTPS']) || strtolower($_SERVER['HTTPS'])==='off') {http_response_code(403);exit('Chỉ mở trang này qua HTTPS.');}
if (!in_array($_SERVER['REQUEST_METHOD'],array('GET','POST'),true)) {http_response_code(405);exit;}
if (!function_exists('openssl_random_pseudo_bytes') || !function_exists('session_start')) {http_response_code(503);exit('Cần kích hoạt OpenSSL và session.');}
ini_set('session.use_strict_mode','1');
ini_set('session.use_only_cookies','1');
session_name('ABCTripsAdmin');
session_set_cookie_params(0,isset($_SERVER['SCRIPT_NAME'])?$_SERVER['SCRIPT_NAME']:'/abc-thong-bao.php','',true,true);
if (!session_start()) {http_response_code(503);exit('Cần bật phiên làm việc PHP.');}
if (!isset($_SESSION['nonce'])) $_SESSION['nonce']=abcRandom();
$result='';$failed=false;
if ($_SERVER['REQUEST_METHOD']==='POST') {
    try {
        if (!hash_equals($_SESSION['nonce'],abcField('nonce'))) throw new Exception('Phiên đã đổi hoặc yêu cầu đã dùng. Hãy tải lại trang.');
        $_SESSION['nonce']=abcRandom();
        abcAdmin(abcField('password'));
        $mode=abcField('mode');
        if ($mode==='send' && abcField('confirm')!=='GUI CHUNG') throw new Exception('Gõ GUI CHUNG để xác nhận gửi đến toàn bộ nhóm chung.');
        $result=abcDeliver($mode,abcField('title'),abcField('body'),abcField('url'));
    } catch(Exception $e) {$result=$e->getMessage();$failed=true;}
}
$nonce=$_SESSION['nonce']; session_write_close();
?>
<!doctype html><html lang="vi"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>ABC Trips · Quản trị thông báo</title>
<style>
*{box-sizing:border-box}body{font:16px/1.5 system-ui,sans-serif;background:#f1f5fb;color:#142e51;margin:0;border-top:4px solid #c51937}main{max-width:620px;margin:30px auto;padding:0 16px}h1{font-size:29px;letter-spacing:-1px;margin:4px 0 10px}small{color:#506883}form{background:white;padding:22px;border-radius:19px;box-shadow:0 6px 30px #1232}label{font-weight:650;font-size:14px;display:block;margin:0 0 15px}input,select,textarea,button{display:block;padding:12px;border-radius:10px;border:1px solid #cad7e5;font:inherit;font-weight:400;width:100%;color:#122c4e;margin-top:6px;background:white}button{border:none;background:#153762;color:white;cursor:pointer;font-weight:650}.all{background:#b51832}details{border-top:1px solid #d8e1ed;padding-top:16px;margin-top:21px}summary{cursor:pointer;color:#ab162e;font-weight:650}output{display:block;border-left:4px solid #20785b;padding:15px;background:#dcf5eb;margin-bottom:16px;overflow-wrap:anywhere}output.bad{background:#ffeaee;border-color:#b51832}p{font-size:14px}strong{color:#bb1733;font-size:13px;letter-spacing:1px}</style></head>
<body><main><strong>ABC TRIPS &nbsp; / &nbsp; QUẢN TRỊ</strong><h1>Gửi thông báo</h1>
<p>Chỉ gửi nội dung dịch vụ công khai. Không ghi tên khách, số điện thoại, điểm đón hoặc thông tin riêng của chuyến.</p>
<?php if ($result!=='') { ?><output class="<?php echo $failed?'bad':'ok'; ?>"><?php echo abcEscape($result); ?></output><?php } ?>
<form method="post" autocomplete="off">
<input type="hidden" name="nonce" value="<?php echo abcEscape($nonce); ?>">
<label>Tiêu đề<input required maxlength="80" name="title" value="<?php echo abcEscape(abcField('title')?:ABC_TITLE); ?>"></label>
<label>Nội dung<input required maxlength="240" name="body" value="<?php echo abcEscape(abcField('body')?:ABC_BODY); ?>"></label>
<label>Khi khách chạm tin<select name="url"><option value="<?php echo ABC_HOME; ?>">Trang taxi</option><option value="https://abc.vn/dat-xe-taxi.html" <?php if(abcField('url')==='https://abc.vn/dat-xe-taxi.html')echo 'selected'; ?>>Đặt xe</option></select></label>
<label>Mật khẩu quản trị<input type="password" name="password" autocomplete="current-password" required maxlength="72"></label>
<button name="mode" value="check">Kiểm tra cấu hình · Không gửi</button>
<button name="mode" value="test">Gửi đến nhóm máy thử</button>
<details><summary>Gửi chung đến các máy đã đăng ký</summary>
<p>Mỗi lần bấm là một yêu cầu gửi mới. Hãy thử trên máy quản trị trước.</p>
<label>Gõ GUI CHUNG để xác nhận<input name="confirm" autocomplete="off"></label>
<button class="all" name="mode" value="send">Gửi thông báo chung</button></details></form>
<p><small>FCM tiếp nhận yêu cầu và chuyển tin theo kết nối, quyền và trạng thái của từng thiết bị.</small></p></main></body></html>
