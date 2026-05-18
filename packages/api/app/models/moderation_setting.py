from sqlalchemy import Text, Integer
from sqlalchemy.orm import Mapped, mapped_column
from app.core.database import Base

class ModerationSetting(Base):
    __tablename__ = "moderation_settings"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    ruleset: Mapped[str] = mapped_column(Text, nullable=False)
