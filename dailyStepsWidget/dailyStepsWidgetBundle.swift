//
//  dailyStepsWidgetBundle.swift
//  dailyStepsWidget
//
//  Created by Andrea Monroy on 12/30/25.
//

import WidgetKit
import SwiftUI

@main
struct DailyStepsWidgetBundle: WidgetBundle {
    var body: some Widget {
        PaperProgressWidget()   // Today's Edition (small, medium, Lock Screen). Kind "dailyStepsWidget", same as v1.
        PaperGossipWidget()     // Gossip Column (small)
    }
}
