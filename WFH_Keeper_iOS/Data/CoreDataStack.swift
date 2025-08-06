import Foundation
import CoreData

class CoreDataStack: ObservableObject {
    lazy var persistentContainer: NSPersistentContainer = {
        let container = NSPersistentContainer(name: "WFHKeeper")
        
        // Set up shared Core Data store location for App Group
        let storeURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.wfhkeeper.app")?
            .appendingPathComponent("WFHKeeper.sqlite")
        
        if let storeURL = storeURL {
            let storeDescription = NSPersistentStoreDescription(url: storeURL)
            storeDescription.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
            storeDescription.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
            container.persistentStoreDescriptions = [storeDescription]
            print("Core Data using App Group store at: \(storeURL)")
        } else {
            print("Could not access App Group container, using default location")
        }
        
        container.loadPersistentStores { _, error in
            if let error = error {
                fatalError("Core Data error: \(error.localizedDescription)")
            }
        }
        return container
    }()
    
    func save() {
        let context = persistentContainer.viewContext
        
        if context.hasChanges {
            do {
                try context.save()
            } catch {
                print("Save error: \(error)")
            }
        }
    }
}

// Preview support
extension CoreDataStack {
    static var preview: CoreDataStack = {
        let result = CoreDataStack()
        let viewContext = result.persistentContainer.viewContext
        
        // Sample data for previews
        let sampleEvent = Event(context: viewContext)
        sampleEvent.id = UUID()
        sampleEvent.title = "Team Meeting"
        sampleEvent.startTime = Date().addingTimeInterval(3600)
        sampleEvent.endTime = Date().addingTimeInterval(7200)
        sampleEvent.location = "Conference Room A"
        sampleEvent.createdAt = Date()
        
        do {
            try viewContext.save()
        } catch {
            print("Preview data creation failed")
        }
        
        return result
    }()
}
