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
        // The gallery shows widgets in this order, so the v2 ones come first.
        PaperProgressWidget()   // v2: Today's Edition (small, medium, Lock Screen)
        PaperGossipWidget()     // v2: Gossip Column (small)
        dailyStepsWidget()      // v1 calendar widget, kept so placed widgets don't go blank
    }
}
