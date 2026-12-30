public sealed class LocalDemoEndingSequence
{
    public const float DragonHoldSeconds = 4f;
    public const float FadeToBlackSeconds = 2f;
    public const float LogoFadeSeconds = 3f;

    public bool Started { get; private set; }
    public float ElapsedSeconds { get; private set; }
    public bool DragonVisible { get { return Started && ElapsedSeconds < DragonHoldSeconds + FadeToBlackSeconds; } }
    public bool BlackScreen { get { return Started && ElapsedSeconds >= DragonHoldSeconds + FadeToBlackSeconds; } }
    public float FadeToBlackAlpha
    {
        get { return Started ? Clamp01((ElapsedSeconds - DragonHoldSeconds) / FadeToBlackSeconds) : 0f; }
    }
    public float LogoAlpha
    {
        get { return Started ? Clamp01((ElapsedSeconds - DragonHoldSeconds - FadeToBlackSeconds) / LogoFadeSeconds) : 0f; }
    }
    public bool TitleVisible { get { return LogoAlpha > 0f; } }

    public void Start()
    {
        Started = true;
        ElapsedSeconds = 0f;
    }

    public void Advance(float deltaTime)
    {
        if (Started && deltaTime > 0f) ElapsedSeconds += deltaTime;
    }

    private static float Clamp01(float value)
    {
        return value < 0f ? 0f : value > 1f ? 1f : value;
    }
}
