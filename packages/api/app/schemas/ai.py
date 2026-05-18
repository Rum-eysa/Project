from pydantic import BaseModel, Field
from typing import Optional

class AIRequest(BaseModel):
    action: str = Field(..., description="Action to perform: suggest_title, continue_writing, shorten, change_tone")
    text: str = Field(..., description="The content of the article or the selected paragraph")
    tone: Optional[str] = Field(None, description="Tone to change to: professional, casual, exciting, empathetic, academic")

class AIResponse(BaseModel):
    result: str = Field(..., description="The generated text response from Gemini AI")
