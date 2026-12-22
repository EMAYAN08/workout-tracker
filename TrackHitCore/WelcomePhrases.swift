import Foundation

public enum WelcomePhrases {
    public static let all: [String] = [
        "One more set.",
        "Show up and lift.",
        "The work is the reward.",
        "Consistency compounds.",
        "Earn this session.",
        "Quiet work. Loud results.",
        "Trust the log.",
        "Leave nothing in the rack.",
        "Today is a training day.",
        "Progress lives here.",
        "The bar does not lie.",
        "Stack another brick.",
        "Train. Log. Repeat.",
        "Stay in the set.",
        "Make the last set count.",
        "Strength is a receipt.",
        "No audience. Just iron.",
        "Clock in. Lift. Clock out.",
        "Slow is still training.",
        "Keep the streak honest.",
        "Volume is a promise kept.",
        "Unrack it. Own it.",
        "Do the boring work.",
        "PRs live in the log.",
        "Grip it and do the work.",
        "Finish the last rep clean.",
        "Heavy is a privilege.",
        "Let the sets add up.",
        "Load the bar. Begin.",
        "Discipline over mood.",
        "Leave better than you arrived.",
        "Notes beat memory.",
        "The plan is the session.",
        "Rest is still training.",
        "You are here. Lift.",
        "Small PRs still count.",
        "No drama. Just plates.",
        "Log it or it did not happen.",
        "Warm up. Then go to work.",
        "Empty bar still counts.",
    ]

    public static func random() -> String {
        all.randomElement() ?? "One more set."
    }
}
