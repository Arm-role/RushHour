using Fusion;
using System.Linq;
using UnityEngine;
using PlayerEvents;
using System.Collections;
using System.Collections.Generic;

public class MasterGameController : NetworkBehaviour
{
    [Header("Dependencies (Assign in Inspector)")]
    [SerializeField] private GameModeData _gameModeData;
    [SerializeField] private ItemLibrary _itemLibrary;

    private GameState _gameState;

    private AssetProvider<Item> _itemCache;
    private ItemSpawnHandle _itemSpawnManager;

    private OrderCreator _orderSpawner;
    private IQuestService _questService;
    private LevelProgression _levelProgression;
    private IQuestStateProvider _questStateProvider;

    public override void Spawned()
    {
        if (!Runner.IsSharedModeMasterClient)
        {
            enabled = false;
            return;
        }

        _orderSpawner = new OrderCreator(_itemCache);
        _levelProgression = new LevelProgression(_gameModeData);

        _orderSpawner.OnOrderSpawn += SpawnOrder;
        _orderSpawner.OnItemSpawn += SpawnItemMaterials;

        _gameState.OnSentItem += OnPlayerSubmitMenu;
        _gameState.OnPlayerOrderExpired += OnOrderExpired;

        StartNextLevel();
    }

    public override void Despawned(NetworkRunner runner, bool hasState)
    {
        _orderSpawner.OnOrderSpawn -= SpawnOrder;
        _orderSpawner.OnItemSpawn -= SpawnItemMaterials;

        _gameState.OnSentItem -= OnPlayerSubmitMenu;
        _gameState.OnPlayerOrderExpired -= OnOrderExpired;
    }

    public void Initialze(GameState gameState, AssetProvider<Item> itemCache, ItemSpawnHandle itemSpawnManager)
    {
        _gameState = gameState;
        _itemCache = itemCache;
        _itemSpawnManager = itemSpawnManager;
    }

    private void StartNextLevel()
    {
        LevelData nextLevel = _levelProgression.AdvanceToNextLevel();
        if (nextLevel != null)
        {
            _questService = new FusionQuestService(_gameState, nextLevel);
            _questStateProvider = (IQuestStateProvider)_questService;
            StartCoroutine(LevelStartFlow(nextLevel));
        }
        else
        {
            _gameState.CurrentPhase = EGameFlow.GameEnd;
        }
    }

    private IEnumerator LevelStartFlow(LevelData levelData)
    {
        _gameState.GlobalLevelIndex = levelData.LevelId;
        _gameState.CurrentRunLevelIndex = _levelProgression.CurrentLevelIndex;
        _gameState.IsRandomLevel = _levelProgression.IsRandomLevel();
        _gameState.MaxGameTime = levelData.MaxGameTime;
        _gameState.GameTimer = levelData.MaxGameTime;
        _gameState.CurrentPhase = EGameFlow.LevelStartPopup;

        float popupTotalTime = 0;

        if (_levelProgression.IsRandomLevel()) popupTotalTime = 5;
        else foreach (var p in levelData.StartPopupSprites) popupTotalTime += p.timer;

        yield return new WaitForSeconds(popupTotalTime);

        var players = PlayerRegistry.Instance.GetAllPlayers().Select(p => p.PlayerRef).ToList();
        _questService.SetupLevel(levelData, players);
        UpdateAllPlayerOrders();

        _gameState.CurrentPhase = EGameFlow.GamePlay;
        SpawnItemTool(_levelProgression.CurrentLevel.ItemHelp);
    }

    private void OnPlayerSubmitMenu(int PlayerId, int MenuId, float ScoreValue)
    {
        var player = PlayerRegistry.Instance.GetPlayer(PlayerId);
        if (player == null) return;

        bool success = _questService.SubmitMenu(player.PlayerRef, MenuId);
        _gameState.TotalScore += ScoreValue;

        if (_questStateProvider.IsLevelComplete)
        {
            StartNextLevel();
        }
        else if (success)
        {
            EventManager.Invoke(new TotalScoreEvent(_gameState.TotalScore));
            UpdatePlayerOrder(player.PlayerRef);
            _gameState.GameTimer = _gameState.MaxGameTime;
        }
    }

    private void OnOrderExpired(int PlayerId)
    {
        if (!Runner.IsSharedModeMasterClient) return;

        var player = PlayerRegistry.Instance.GetPlayer(PlayerId);
        if (player == null) return;

        _questService.AssignNewQuestToPlayer(player.PlayerRef);
        UpdatePlayerOrder(player.PlayerRef);
    }

    private void UpdateAllPlayerOrders()
    {
        var assignments = _questStateProvider.PlayerAssignments;

        foreach (var assignment in assignments)
        {
            UpdatePlayerOrder(assignment.Key);
        }
    }

    private async void UpdatePlayerOrder(PlayerRef player)
    {
        var assignments = _questStateProvider.PlayerAssignments;
        if (assignments.TryGetValue(player, out int menuId) && menuId != -1)
        {
            Menu menuToSpawn = FindMenuById(menuId);
            if (menuToSpawn != null)
            {
                await _orderSpawner.CreateOrder(player.PlayerId, menuToSpawn);
            }
        }
    }

    private void SpawnOrder((Item, int) orderItem, int playerID)
    {
        int orderID = _itemLibrary.FindIdByName(orderItem.Item1.Name);

        byte[] orderIDb = ByteConverter.IntToBytes(orderID);
        byte[] menuIDb = ByteConverter.IntToBytes(orderItem.Item2);

        _gameState.RPC_RequestOrderSpawn(orderIDb, menuIDb, playerID);
    }

    private void SpawnItemTool(Item[] items)
    {
        var players = PlayerRegistry.Instance.GetAllPlayers().Select(p => p.PlayerRef).ToList();
        List<Item> availableItems = new List<Item>(items);

        var playerItemMap = DistributeItemsFairly(availableItems, players);

        foreach (var kvp in playerItemMap)
        {
            PlayerRef target = kvp.Key;
            List<Item> playerItems = kvp.Value;

            if (playerItems.Count > 0)
            {
                int[] itemIds = playerItems.Select(i => _itemLibrary.FindIdByName(i.Name)).ToArray();
                byte[] itemBytes = ByteConverter.IntArrayToBytes(itemIds);

                _gameState.RPC_RequestItemSpawn(itemBytes, target);
            }
        }
    }

    private void SpawnItemMaterials(List<Item> items)
    {
        var players = PlayerRegistry.Instance.GetAllPlayers().Select(p => p.PlayerRef).ToList();

        var playerItemMap = DistributeItemsFairly(items, players);

        foreach (var kvp in playerItemMap)
        {
            PlayerRef target = kvp.Key;
            List<Item> playerItems = kvp.Value;

            if (playerItems.Count > 0)
            {
                int[] itemIds = playerItems.Select(i => _itemLibrary.FindIdByName(i.Name)).ToArray();
                byte[] itemBytes = ByteConverter.IntArrayToBytes(itemIds);

                _gameState.RPC_RequestItemSpawn(itemBytes, target);
            }
        }
    }

    private Dictionary<PlayerRef, List<Item>> DistributeItemsFairly(List<Item> items, List<PlayerRef> players)
    {
        var distribution = new Dictionary<PlayerRef, List<Item>>();
        if (items == null || items.Count == 0 || players == null || players.Count == 0)
            return distribution;

        foreach (var p in players) distribution[p] = new List<Item>();

        var shuffledItems = items.OrderBy(x => UnityEngine.Random.value).ToList();

        var shuffledPlayers = players.OrderBy(x => UnityEngine.Random.value).ToList();

        int playerCount = shuffledPlayers.Count;
        for (int i = 0; i < shuffledItems.Count; i++)
        {
            var targetPlayer = shuffledPlayers[i % playerCount];
            distribution[targetPlayer].Add(shuffledItems[i]);
        }

        return distribution;
    }

    private Menu FindMenuById(int id)
    {
        return _gameModeData.LevelList
            .SelectMany(l => l.MenuList)
            .FirstOrDefault(m => m.ID == id);
    }
}