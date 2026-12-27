#if DEBUG
import Foundation

/// The people, projects and tasks in the marketing screenshots. All invented. Dates are relative to today, so the
/// screenshots look current whenever they are taken.
public enum DemoContent {
    // The server ids the screenshot scenes open.
    public static let websiteProject = 5
    public static let kitchenProject = 3
    public static let tripProject = 7
    public static let tripTask = 701

    /// SF Symbols by project server id, for the preferences (`Customisation.projectIcons`).
    public static let projectIcons = [
        "2": "house", "3": "hammer", "4": "briefcase", "5": "globe", "6": "person.2", "7": "airplane", "8": "leaf"
    ]

    static var user: [String: Any] {
        [
            "id": 1, "username": "robin", "name": "Robin Ellis",
            "settings": ["default_project_id": 1, "week_start": 1, "language": "en"] as [String: Any]
        ]
    }

    static let people = [
        DemoPerson(id: 1, name: "Robin Ellis", username: "robin"),
        DemoPerson(id: 2, name: "Priya Shah", username: "priya"),
        DemoPerson(id: 3, name: "Tom Okafor", username: "tom"),
        DemoPerson(id: 4, name: "Mia Lindqvist", username: "mia")
    ]

    static let labels = [
        DemoLabel(id: 1, title: "design", colour: "8b5cf6"), DemoLabel(id: 2, title: "content", colour: "0ea5e9"),
        DemoLabel(id: 3, title: "build", colour: "10b981"), DemoLabel(id: 4, title: "errands", colour: "f59e0b"),
        DemoLabel(id: 5, title: "health", colour: "ec4899"), DemoLabel(id: 6, title: "family", colour: "f97316"),
        DemoLabel(id: 7, title: "travel", colour: "14b8a6")
    ]

    static let projects = [
        DemoProject(id: 1, title: "Inbox", colour: ""),
        DemoProject(id: 2, title: "Home", colour: "f97316"),
        DemoProject(id: 3, title: "Kitchen Renovation", colour: "f59e0b", parent: 2, favourite: true),
        DemoProject(id: 4, title: "Work", colour: "3b82f6"),
        DemoProject(
            id: 5, title: "Website Relaunch", colour: "8b5cf6", parent: 4, favourite: true,
            columns: ["To do", "In progress", "Review", "Done"]
        ),
        DemoProject(id: 6, title: "Team Offsite", colour: "0ea5e9", parent: 4),
        DemoProject(id: 7, title: "Lisbon Trip", colour: "14b8a6", favourite: true),
        DemoProject(id: 8, title: "Garden", colour: "10b981")
    ]

    static let tasks: [DemoTask] = everyday + home + kitchen + website + offsite + trip + garden

    private static let everyday: [DemoTask] = [
        DemoTask(id: 101, project: 1, title: "Post birthday card to Grandad", due: .day(0), labels: [4, 6]),
        DemoTask(id: 102, project: 1, title: "Renew library books", due: .day(3), labels: [4]),
        DemoTask(id: 103, project: 1, title: "Look up beginner pottery classes")
    ]

    private static let home: [DemoTask] = [
        DemoTask(id: 201, project: 2, title: "Pick up prescription", due: .at(0, 17, 30), priority: 3, labels: [4, 5]),
        DemoTask(id: 202, project: 2, title: "Cook dinner with Mia", due: .at(0, 19), labels: [6]),
        DemoTask(id: 203, project: 2, title: "Put the recycling out", due: .at(0, 21), repeatDays: 7),
        DemoTask(id: 204, project: 2, title: "Dentist check-up", due: .at(1, 9, 30), labels: [5]),
        DemoTask(id: 205, project: 2, title: "Swimming lessons", due: .at(4, 10), labels: [6], repeatDays: 7),
        DemoTask(id: 206, project: 2, title: "Compare energy tariffs", due: .day(6)),
        DemoTask(id: 207, project: 2, title: "Fix the squeaky door", done: true),
        DemoTask(id: 208, project: 2, title: "Order printer ink", done: true)
    ]

    private static let kitchen: [DemoTask] = [
        DemoTask(id: 301, project: 3, title: "Agree the layout", starts: .day(-9), ends: .day(-6), done: true, blocks: [302]),
        DemoTask(id: 302, project: 3, title: "Order cabinets", starts: .day(-5), ends: .day(-3), done: true, blocks: [303]),
        DemoTask(id: 303, project: 3, title: "Remove old units", starts: .day(-2), ends: .day(0), progress: 0.6, blocks: [304]),
        DemoTask(id: 304, project: 3, title: "Wiring and plumbing", starts: .day(1), ends: .day(4), blocks: [305]),
        DemoTask(id: 305, project: 3, title: "Plaster and paint", starts: .day(5), ends: .day(8), blocks: [306]),
        DemoTask(id: 306, project: 3, title: "Fit the cabinets", starts: .day(9), ends: .day(12), blocks: [307]),
        DemoTask(id: 307, project: 3, title: "Lay the worktops", starts: .day(13), ends: .day(14), blocks: [308]),
        DemoTask(id: 308, project: 3, title: "Tile the splashback", starts: .day(15), ends: .day(17)),
        DemoTask(id: 309, project: 3, title: "Choose wall tiles", due: .day(2), starts: .day(-1), ends: .day(2), labels: [1]),
        DemoTask(id: 310, project: 3, title: "Book the electrician", starts: .day(-6), ends: .day(-5), done: true)
    ]

    private static let website: [DemoTask] = [
        DemoTask(
            id: 501, project: 5, title: "Design the new home page", due: .day(1), priority: 4, labels: [1], people: [2, 4],
            column: 1, cover: 9001, progress: 0.7
        ),
        DemoTask(
            id: 502, project: 5, title: "Send draft copy to Priya", due: .at(0, 11), priority: 4, labels: [2], people: [1],
            favourite: true, column: 1
        ),
        DemoTask(id: 503, project: 5, title: "Set up the staging site", due: .day(2), labels: [3], people: [3], column: 1),
        DemoTask(id: 504, project: 5, title: "Choose the brand colours", due: .day(0), labels: [1], people: [4], column: 2, cover: 9002),
        DemoTask(id: 505, project: 5, title: "Write the pricing page", due: .day(4), labels: [2], people: [1, 2], column: 2),
        DemoTask(id: 506, project: 5, title: "Photograph the studio", due: .day(5), labels: [2], people: [4], cover: 9003),
        DemoTask(id: 507, project: 5, title: "Test on older phones", due: .day(8), labels: [3], people: [3]),
        DemoTask(id: 508, project: 5, title: "Plan the launch email", due: .day(9), labels: [2], people: [2]),
        DemoTask(id: 509, project: 5, title: "Agree the site map", labels: [2], people: [1, 2], done: true, column: 3),
        DemoTask(id: 510, project: 5, title: "Pick a typeface", labels: [1], people: [4], done: true, column: 3),
        DemoTask(id: 511, project: 5, title: "Interview five customers", labels: [2], people: [2], done: true, column: 3)
    ]

    private static let offsite: [DemoTask] = [
        DemoTask(id: 601, project: 6, title: "Shortlist three venues", due: .day(1), people: [3]),
        DemoTask(id: 602, project: 6, title: "Ask about dietary needs", due: .day(5)),
        DemoTask(id: 603, project: 6, title: "Agree the dates", done: true)
    ]

    private static let trip: [DemoTask] = [
        DemoTask(
            id: tripTask, project: 7, title: "Plan four days in Lisbon", due: .day(6), priority: 3, labels: [6, 7], people: [1, 4],
            favourite: true, notes: tripNotes, progress: 0.5,
            comments: [DemoComment(author: 4, text: "The rooftop place takes bookings from Monday. Shall I ring them?", hoursAgo: 2)]
        ),
        DemoTask(id: 702, project: 7, title: "Book the flights", done: true, parent: tripTask),
        DemoTask(id: 703, project: 7, title: "Reserve the flat in Alfama", done: true, parent: tripTask),
        DemoTask(id: 704, project: 7, title: "Buy tram passes", due: .day(3), labels: [7], parent: tripTask),
        DemoTask(id: 705, project: 7, title: "Check passports", due: .day(2), priority: 4, labels: [7]),
        DemoTask(id: 706, project: 7, title: "Pack walking shoes", due: .day(10), labels: [7])
    ]

    private static let garden: [DemoTask] = [
        DemoTask(id: 801, project: 8, title: "Water the seedlings", due: .day(0), repeatDays: 2),
        DemoTask(id: 802, project: 8, title: "Plant the spring bulbs", due: .day(4)),
        DemoTask(id: 803, project: 8, title: "Mend the fence panel", done: true)
    ]

    private static let tripNotes = """
        <p>Four slow days: <strong>good food</strong>, a little walking, and one day by the sea.</p>\
        <h2>Must do</h2>\
        <ul data-type="taskList">\
        <li data-type="taskItem" data-checked="true"><p>Ride tram 28 early</p></li>\
        <li data-type="taskItem" data-checked="false"><p>Custard tarts in Bel\u{e9}m</p></li>\
        <li data-type="taskItem" data-checked="false"><p>Sunset from the castle walls</p></li>\
        </ul>\
        <blockquote><p>Leave the last afternoon free.</p></blockquote>
        """
}
#endif
