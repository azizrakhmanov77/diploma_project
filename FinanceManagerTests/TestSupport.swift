@testable import FinanceManager

/// В тестовой цели вместе с Foundation видна ObjectiveC.Category (тип среды выполнения Objective-C),
/// и имя модели категории становится неоднозначным. Объявление в самом модуле тестов имеет приоритет
/// над импортированными, поэтому во всех тестах `Category` означает модель приложения.
typealias Category = FinanceManager.Category
