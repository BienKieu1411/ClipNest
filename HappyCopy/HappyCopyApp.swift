//
//  HappyCopyApp.swift
//  HappyCopy
//
//  Created by Nguyen Huy Hoang on 3/11/25.
//

import SwiftUI

@main
struct HappyCopyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        // History opens below the menu-bar icon; Settings open in their own centred window.
        Settings { EmptyView() }
    }
}
