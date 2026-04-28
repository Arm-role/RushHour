using UnityEngine;

public class CameraBoundWalls : MonoBehaviour
{
    public Camera cam;
    public float transportThickness = 1f;
    public float transportOffset = 1f;


    public float thickness = 1f;

    public BoxCollider2D LeftTransport;
    public BoxCollider2D RightTransport;

    public BoxCollider2D leftWall;
    public BoxCollider2D rightWall;
    public BoxCollider2D topWall;
    public BoxCollider2D bottomWall;

    void LateUpdate()
    {
        if (cam == null) cam = Camera.main;

        float height = cam.orthographicSize * 2;
        float width = height * cam.aspect;

        LeftTransport.size = new Vector2(transportThickness , height);
        LeftTransport.offset = new Vector2(-width / 2 - transportThickness / 2 - transportOffset, 0);

        // Right
        RightTransport.size = new Vector2(transportThickness, height);
        RightTransport.offset = new Vector2(width / 2 + transportThickness / 2 + transportOffset, 0);

        // Left
        leftWall.size = new Vector2(thickness, height);
        leftWall.offset = new Vector2(-width / 2 - thickness / 2, 0);

        // Right
        rightWall.size = new Vector2(thickness, height);
        rightWall.offset = new Vector2(width / 2 + thickness / 2, 0);

        // Top
        topWall.size = new Vector2(width, thickness);
        topWall.offset = new Vector2(0, height / 2 + thickness / 2);

        // Bottom
        bottomWall.size = new Vector2(width, thickness);
        bottomWall.offset = new Vector2(0, -height / 2 - thickness / 2);
    }
}
