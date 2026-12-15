source 'https://github.com/tourmalinelabs/iOSTLKitSDK.git'
source 'https://github.com/CocoaPods/Specs.git'

platform :ios, '15.0'

use_frameworks!
inhibit_all_warnings!

pod 'TLKit', '24.0.26120701'

target 'TLKitExampleObjc'
target 'TLKitExampleSwift'
target 'TLKitExampleSwiftUI'

post_install do |installer|
  installer.pods_project.root_object.attributes['LastUpgradeCheck'] = '2730'

  # Let each pod inherit the iOS deployment target from the project.
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings.delete 'IPHONEOS_DEPLOYMENT_TARGET'
    end
  end
end
