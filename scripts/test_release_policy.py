import unittest
from check_release import check, PACKAGE
PIN='ab'*32
CERT='Signer #1 certificate SHA-256 digest: '+PIN
XML=f'<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="{PACKAGE}"><application android:allowBackup="false" android:usesCleartextTraffic="false"/></manifest>'

class Policy(unittest.TestCase):
    def test_baseline(self): check(XML,CERT,PIN)
    def test_foreground_microphone_permission(self):
        check(XML.replace('<application', '<uses-permission android:name="android.permission.RECORD_AUDIO"/><application'), CERT, PIN)
    def test_google_revocation_service(self):
        name = 'com.google.android.gms.auth.api.signin.RevocationBoundService'
        permission = 'com.google.android.gms.auth.api.signin.permission.REVOCATION_NOTIFICATION'
        component = f'<service android:name="{name}" android:exported="true" android:permission="{permission}"/>'
        def with_component(value):
            return XML.replace('/></manifest>', '>'+value+'</application></manifest>')
        valid = with_component(component)
        check(valid, CERT, PIN)
        cases = [
            with_component(component.replace(f' android:permission="{permission}"', '')),
            with_component(component.replace(permission, 'android.permission.DUMP')),
            with_component(component.replace(name, 'example.OtherService')),
            with_component(component.replace('<service ', '<receiver ')),
            valid.replace('<application', f'<permission android:name="{permission}"/><application'),
        ]
        for xml in cases:
            with self.subTest(xml=xml), self.assertRaises(ValueError):
                check(xml, CERT, PIN)

    def test_rejections(self):
        cases=[(XML.replace(PACKAGE,PACKAGE+'.demo'),CERT),
               (XML,CERT+'\nSigner #1 certificate DN: CN=Android Debug'),
               (XML,CERT.replace(PIN,'cd'*32)),(XML,''),(XML,CERT+'\n'+CERT),
               (XML.replace('<application','<uses-permission android:name="android.permission.READ_CONTACTS"/><application'),CERT),
               (XML.replace('/></manifest>','><service android:exported="true"/></application></manifest>'),CERT)]
        for attr in ('debuggable','testOnly','allowBackup','usesCleartextTraffic'):
            cases.append((XML.replace('android:'+attr+'="false"','').replace('<application','<application android:'+attr+'="true"'),CERT))
        for i,(xml,cert) in enumerate(cases):
            with self.subTest(case=i), self.assertRaises(ValueError): check(xml,cert,PIN)
if __name__=='__main__': unittest.main()
