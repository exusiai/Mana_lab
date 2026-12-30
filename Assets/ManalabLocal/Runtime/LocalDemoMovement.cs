using System;

/// <summary>Pure world-space movement shared by gameplay and automated behavior tests.</summary>
public sealed class LocalDemoMovement
{
    public const float WalkSpeedMetersPerSecond = 3f;
    public const float MovementBudgetPerTurnMeters = 2.5f;
    public const float MinX = -6.5f;
    public const float MaxX = 6.5f;
    public const float MinY = -4.4f;
    public const float MaxY = 4.4f;
    public const float AttackRangeMeters = 2.2f;
    public const float InspectRangeMeters = 8.5f;
    public const float OperateRangeMeters = 5f;

    private readonly float[] x = new float[3];
    private readonly float[] y = new float[3];
    private int activeMember;
    private float targetX, targetY;
    private bool hasTarget;

    public int ActiveMember { get { return activeMember; } }
    public float EnemyX { get; private set; }
    public float EnemyY { get; private set; }
    public float MovementLeftMeters { get; private set; }
    public float LastMovedDistanceMeters { get; private set; }
    public bool LastMoveBlockedByBoundary { get; private set; }
    public bool HasTarget { get { return hasTarget; } }
    public float TargetX { get { return targetX; } }
    public float TargetY { get { return targetY; } }

    public LocalDemoMovement()
    {
        x[0] = .26f; y[0] = -2.464f;
        x[1] = -.26f; y[1] = -2.816f;
        x[2] = .78f; y[2] = -2.816f;
        EnemyX = .26f; EnemyY = 1.76f;
        BeginTurn(0);
    }

    public void BeginTurn(int member)
    {
        activeMember = ClampMember(member);
        MovementLeftMeters = MovementBudgetPerTurnMeters;
        LastMovedDistanceMeters = 0f;
        LastMoveBlockedByBoundary = false;
        hasTarget = false;
    }

    public float GetX(int member) { return x[ClampMember(member)]; }
    public float GetY(int member) { return y[ClampMember(member)]; }
    public float DistanceToEnemy(int member)
    {
        float dx = GetX(member) - EnemyX, dy = GetY(member) - EnemyY;
        return (float)Math.Sqrt(dx * dx + dy * dy);
    }

    public bool SetTarget(float worldX, float worldY)
    {
        if (!Inside(worldX, worldY)) return false;
        targetX = worldX; targetY = worldY; hasTarget = true;
        return true;
    }

    public float Advance(float deltaTime, float directionX, float directionY)
    {
        LastMovedDistanceMeters = 0f;
        LastMoveBlockedByBoundary = false;
        if (deltaTime <= 0f || MovementLeftMeters <= .0001f) return 0f;

        float dx = directionX, dy = directionY;
        float directionLength = (float)Math.Sqrt(dx * dx + dy * dy);
        float targetDistance = float.PositiveInfinity;
        if (directionLength > .001f)
        {
            dx /= directionLength; dy /= directionLength;
            hasTarget = false;
        }
        else if (hasTarget)
        {
            dx = targetX - x[activeMember]; dy = targetY - y[activeMember];
            targetDistance = (float)Math.Sqrt(dx * dx + dy * dy);
            if (targetDistance <= .001f) { hasTarget = false; return 0f; }
            dx /= targetDistance; dy /= targetDistance;
        }
        else return 0f;

        float requested = Math.Min(WalkSpeedMetersPerSecond * deltaTime, MovementLeftMeters);
        requested = Math.Min(requested, targetDistance);
        float allowed = requested;
        if (dx > .000001f) allowed = Math.Min(allowed, (MaxX - x[activeMember]) / dx);
        if (dx < -.000001f) allowed = Math.Min(allowed, (MinX - x[activeMember]) / dx);
        if (dy > .000001f) allowed = Math.Min(allowed, (MaxY - y[activeMember]) / dy);
        if (dy < -.000001f) allowed = Math.Min(allowed, (MinY - y[activeMember]) / dy);
        allowed = Math.Max(0f, allowed);

        x[activeMember] += dx * allowed;
        y[activeMember] += dy * allowed;
        MovementLeftMeters = Math.Max(0f, MovementLeftMeters - allowed);
        LastMovedDistanceMeters = allowed;
        LastMoveBlockedByBoundary = allowed + .0001f < requested;
        if (hasTarget && (targetDistance <= allowed + .001f || LastMoveBlockedByBoundary)) hasTarget = false;
        return allowed;
    }

    public bool MoveBy(float deltaX, float deltaY)
    {
        LastMovedDistanceMeters = 0f;
        LastMoveBlockedByBoundary = false;
        float distance = (float)Math.Sqrt(deltaX * deltaX + deltaY * deltaY);
        if (distance <= .0001f || distance > MovementLeftMeters + .0001f) return false;
        float nextX = x[activeMember] + deltaX, nextY = y[activeMember] + deltaY;
        if (!Inside(nextX, nextY)) { LastMoveBlockedByBoundary = true; return false; }
        x[activeMember] = nextX; y[activeMember] = nextY;
        MovementLeftMeters = Math.Max(0f, MovementLeftMeters - distance);
        LastMovedDistanceMeters = distance; hasTarget = false;
        return true;
    }

    public void MoveEnemyTowardClosest(float maxMeters)
    {
        int closestMember = 0;
        float closestDistance = DistanceToEnemy(0);
        for (int i = 1; i < 3; i++)
        {
            float distance = DistanceToEnemy(i);
            if (distance < closestDistance) { closestDistance = distance; closestMember = i; }
        }
        if (closestDistance <= .0001f || maxMeters <= 0f) return;
        float step = Math.Min(maxMeters, closestDistance);
        EnemyX += (x[closestMember] - EnemyX) / closestDistance * step;
        EnemyY += (y[closestMember] - EnemyY) / closestDistance * step;
    }

    private static bool Inside(float px, float py)
    {
        return px >= MinX && px <= MaxX && py >= MinY && py <= MaxY;
    }

    private static int ClampMember(int member) { return Math.Max(0, Math.Min(2, member)); }
}

