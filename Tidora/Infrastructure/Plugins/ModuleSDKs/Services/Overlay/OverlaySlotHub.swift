import UIKit

@objc protocol OverlaySlotObserving: AnyObject {
    func overlaySlotDidDrop(slotId: String, view: UIView)
}

/// Weak-map registry for overlay-slot hosts. JS setHost({hostId}) resolves through this.
final class OverlaySlotHub {
    static let shared = OverlaySlotHub()

    private let slots = NSMapTable<NSString, UIView>.strongToWeakObjects()
    private let observers = NSHashTable<AnyObject>.weakObjects()
    private let lock = NSLock()

    private init() {}

    func put(slotId: String, view: UIView) {
        guard !slotId.isEmpty else { return }
        lock.lock()
        slots.setObject(view, forKey: slotId as NSString)
        lock.unlock()
    }

    func drop(slotId: String, view: UIView?) {
        guard !slotId.isEmpty else { return }
        lock.lock()
        let existing = slots.object(forKey: slotId as NSString)
        if let view, existing !== view {
            lock.unlock()
            return
        }
        guard let existing else {
            lock.unlock()
            return
        }
        slots.removeObject(forKey: slotId as NSString)
        let watchers = observers.allObjects
        lock.unlock()
        for item in watchers {
            (item as? OverlaySlotObserving)?.overlaySlotDidDrop(slotId: slotId, view: existing)
        }
    }

    func contains(slotId: String, view: UIView) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return slots.object(forKey: slotId as NSString) === view
    }

    func resolve(slotId: String) -> UIView? {
        lock.lock()
        let view = slots.object(forKey: slotId as NSString)
        lock.unlock()
        guard let view, view.window != nil else { return nil }
        return view
    }

    func addObserver(_ observer: OverlaySlotObserving) {
        lock.lock()
        observers.add(observer)
        lock.unlock()
    }

    func removeObserver(_ observer: OverlaySlotObserving) {
        lock.lock()
        observers.remove(observer)
        lock.unlock()
    }
}
