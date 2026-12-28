<?php
// Offline. Does not call OAuth, FCM, or the website.
define('ABC_PUSH_INCLUDE_ONLY', true);
require dirname(__DIR__) . '/website/abc-thong-bao.php';
function verifyItem($ok, $name) {
    if (!$ok) throw new Exception('FAIL ' . $name);
    echo "OK  ".$name."\n";
}
foreach (array('check','test','send') as $m) {
    $v=abcPayload($m,'ABC Trips','Thử với tiếng Việt',ABC_HOME);
    verifyItem($v['validate_only']===($m==='check') &&
        $v['message']['topic']===($m==='send'?'abc_trips_public_v1':'abc_trips_test_v1') &&
        $v['message']['data']['url']===ABC_HOME &&
        $v['message']['android']['notification']['channel_id']==='trips_high',$m);
}
foreach (array(array('send','','ok',ABC_HOME),array('send','A','ok','https://abc.vn.evil.test/taxi.html'),array('test','A',str_repeat('x',241),ABC_HOME),array('typo','A','B',ABC_HOME)) as $idx=>$args) {
    $caught=false;
    try {call_user_func_array('abcPayload',$args);} catch(Exception $e) {$caught=true;}
    verifyItem($caught,'reject '.$idx);
}
$pass=str_repeat('a',30);
putenv('ABC_PUSH_PASSWORD_HASH='.password_hash($pass,PASSWORD_BCRYPT));
abcAdmin($pass);
$caught=false;
try {abcAdmin('invalid');} catch(Exception $e){$caught=true;}
verifyItem($caught,'admin password');
if (function_exists('openssl_pkey_new')) {
    $pair=openssl_pkey_new(array('private_key_bits'=>2048,'private_key_type'=>OPENSSL_KEYTYPE_RSA));
    openssl_pkey_export($pair,$pem);
    $jwt=abcSign(array('client_email'=>'demo@example.invalid','private_key'=>$pem),time());
    $parts=explode('.',$jwt);
    $pub=openssl_pkey_get_details($pair);
    $sig=base64_decode(strtr($parts[2],'-_','+/'));
    verifyItem(openssl_verify($parts[0].'.'.$parts[1],$sig,$pub['key'],OPENSSL_ALGO_SHA256)===1,'local JWT signature');
}
