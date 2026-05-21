from pydantic import BaseModel, ConfigDict
from pydantic import Field
from typing import Optional
from datetime import datetime


class CommentCreate(BaseModel):
    content: str = Field(..., min_length=1, max_length=1000)


class CommentRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    content: str
    author_id: str
    article_id: str
    created_at: datetime
    updated_at: Optional[datetime] = None


class CommentListItem(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    content: str
    author_id: str
    author_username: str
    created_at: datetime
