//
//  SupabaseConfig.swift
//  dailySteps v2
//
//  Where the daily comic and gossip live. Paste your project's values here:
//  Supabase dashboard → Project Settings → API.
//
//  • url:     the "Project URL", like https://abcdefgh.supabase.co
//  • anonKey: the "Publishable key" (sb_publishable_…) from Project Settings → API Keys,
//             or the older "anon public" key. It's safe to ship in the app: the database
//             only lets it READ published editions (see supabase/setup.sql).
//  Never put the "service_role" key in the app.
//
//  Until these are filled in, the paper uses Pip's built-in comics and gossip.
//

import Foundation

enum SupabaseConfig {
    static let url = "https://rujltkyjkpywosuhlwde.supabase.co"
    static let anonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InJ1amx0a3lqa3B5d29zdWhsd2RlIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY0MjA2MDAsImV4cCI6MjExMTk5NjYwMH0.7CBX1QJ5-tTw48L3vCV6qCTsDRxhhA3IZO9r-nkM70I"

    static var isConfigured: Bool {
        !url.contains("YOUR-PROJECT") && !anonKey.contains("PASTE")
    }
}
