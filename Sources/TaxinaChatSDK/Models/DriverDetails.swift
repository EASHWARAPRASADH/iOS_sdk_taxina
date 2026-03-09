import Foundation

public struct DriverDetails {
    public let name: String
    public let carNumber: String
    public let carModel: String
    public let photoUrl: String?
    public let rating: Double
    
    public init(name: String, carNumber: String, carModel: String, photoUrl: String? = nil, rating: Double = 5.0) {
        self.name = name
        self.carNumber = carNumber
        self.carModel = carModel
        self.photoUrl = photoUrl
        self.rating = rating
    }
}
