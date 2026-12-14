import unittest
from firebase_options_from_google_services import generate

def fixture(package='com.example.chatboard', project='chatboard-b98f3'):
    return {
        'project_info': {
            'project_number': '12345678',
            'project_id': project,
            'storage_bucket': 'example.appspot.com',
        },
        'client': [{
            'client_info': {
                'mobilesdk_app_id': '1:12345678:android:abcd',
                'android_client_info': {'package_name': package},
            },
            'api_key': [{'current_key': 'example-public-api-key'}],
        }],
    }

class GenerateOptionsTest(unittest.TestCase):
    def test_generates_android_options(self):
        source = generate(fixture(), 'com.example.chatboard', 'chatboard-b98f3')
        self.assertIn('projectId: "chatboard-b98f3"', source)
        self.assertIn('apiKey: "example-public-api-key"', source)
        self.assertIn('defaultTargetPlatform == TargetPlatform.android', source)

    def test_rejects_wrong_project(self):
        with self.assertRaisesRegex(ValueError, 'project mismatch'):
            generate(fixture(project='other'), 'com.example.chatboard', 'chatboard-b98f3')

    def test_rejects_wrong_package(self):
        with self.assertRaisesRegex(ValueError, 'Expected one Android client'):
            generate(fixture(package='com.other'), 'com.example.chatboard', 'chatboard-b98f3')

    def test_rejects_missing_api_key(self):
        data = fixture()
        data['client'][0]['api_key'] = []
        with self.assertRaisesRegex(ValueError, 'no API key'):
            generate(data, 'com.example.chatboard', 'chatboard-b98f3')

if __name__ == '__main__':
    unittest.main()
