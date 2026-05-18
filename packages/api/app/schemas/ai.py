from pydantic import BaseModel, Field
from typing import Optional

class AIRequest(BaseModel):
    action: str = Field(..., description="Action to perform: suggest_title, continue_writing, shorten, change_tone")
    text: str = Field(..., description="The content of the article or the selected paragraph")
    tone: Optional[str] = Field(None, description="Tone to change to: professional, casual, exciting, empathetic, academic")

class AIResponse(BaseModel):
    result: str = Field(..., description="The generated text response from Gemini AI")


class RulesetRequest(BaseModel):
    ruleset: str = Field(..., description="The new system ruleset to apply for AI content moderation")

class ModerationQueueItem(BaseModel):
    id: str
    title: str
    author_name: str
    moderation_score: float
    moderation_status: str
    moderation_reason: Optional[str] = None
    published_at: Optional[str] = None


class ReportRequest(BaseModel):
    reason: str = Field(..., description="The reason why the user is reporting the content")

class ReportQueueItem(BaseModel):
    id: str
    article_id: str
    article_title: str
    author_name: str
    reporter_name: str
    reason: str
    status: str
    created_at: str
    moderation_score: float
    moderation_status: str
    moderation_reason: Optional[str] = None


class UserAdminListItem(BaseModel):
    id: str
    email: str
    username: str
    display_name: Optional[str] = None
    is_active: bool
    created_at: str
