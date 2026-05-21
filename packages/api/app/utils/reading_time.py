"""
US-009: Okuma Süresi Tahmini - Utility fonksiyonları
"""


def calculate_reading_time(content: str, words_per_minute: int = 200) -> int:
    """
    Makale içeriğinden okuma süresini hesapla.
    
    Args:
        content: Makale içeriği (HTML, Markdown veya plain text olabilir)
        words_per_minute: Dakika başına kelime sayısı (default: 200)
    
    Returns:
        Dakika cinsinden okuma süresi (minimum 1 dakika)
    
    Example:
        >>> calculate_reading_time("This is a test article with about fifty words in total and more")
        1  # Çünkü 200 kelime/dk'dan az
    """
    # HTML etiketlerini basitçe temizle (daha ileri HTML parsing için beautifulsoup kullanılabilir)
    import re
    
    # HTML etiketlerini kaldır
    text = re.sub(r'<[^>]+>', '', content)
    
    # Markdown başlıklarını kaldır
    text = re.sub(r'#+\s+', '', text)
    
    # Kelime sayısını hesapla (boşlukla ayrılmış)
    word_count = len(text.split())
    
    # Okuma süresini hesapla
    reading_time = max(1, round(word_count / words_per_minute))
    
    return reading_time


def format_reading_time(minutes: int) -> str:
    """
    Okuma süresini okunaklı formatta döndür.
    
    Args:
        minutes: Dakika cinsinden okuma süresi
    
    Returns:
        Okunaklı format: "5 dakika oku"
    
    Example:
        >>> format_reading_time(5)
        "5 dakika oku"
        >>> format_reading_time(1)
        "1 dakika oku"
    """
    if minutes == 1:
        return "1 dakika oku"
    return f"{minutes} dakika oku"


def get_word_count(content: str) -> int:
    """
    Makale içeriğindeki kelime sayısını hesapla.
    
    Args:
        content: Makale içeriği
    
    Returns:
        Kelime sayısı
    """
    import re
    
    # HTML etiketlerini kaldır
    text = re.sub(r'<[^>]+>', '', content)
    
    # Markdown başlıklarını kaldır
    text = re.sub(r'#+\s+', '', text)
    
    # Boş satırları kaldır
    text = re.sub(r'\s+', ' ', text).strip()
    
    # Kelime sayısını döndür
    return len(text.split()) if text else 0
