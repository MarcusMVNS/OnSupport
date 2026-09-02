import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../widgets/app_bottom_nav_bar.dart';

/// Tela de Gestão de Usuários do OnSupport (Aprovações, Papéis e Permissões).
class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'Todos';
  int _currentNavIndex = 4; // Empresa / Admin ativo

  final List<String> _filters = ['Todos', 'Pendentes', 'Técnicos', 'Requerentes'];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildTopAppBar(),
      bottomNavigationBar: AppBottomNavBar(
        showCompanyTab: true,
        currentIndex: _currentNavIndex,
        onTap: (index) {
          setState(() {
            _currentNavIndex = index;
          });
          if (index == 4 && Navigator.canPop(context)) {
            Navigator.pop(context);
          }
        },
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Título da Tela
                  Text(
                    'Gestão de Usuários',
                    style: AppTextStyles.screenTitle.copyWith(fontSize: 24),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Gerencie acessos e permissões no sistema.',
                    style: AppTextStyles.screenSubtitle,
                  ),
                  const SizedBox(height: 18),

                  // Barra de Busca
                  _buildSearchBar(),
                  const SizedBox(height: 14),

                  // Chips de Filtro
                  _buildFilterChips(),
                  const SizedBox(height: 24),

                  // Seção 1: Aguardando Aprovação (Se o filtro permitir)
                  if (_selectedFilter == 'Todos' || _selectedFilter == 'Pendentes') ...[
                    _buildSectionHeader('AGUARDANDO APROVAÇÃO'),
                    const SizedBox(height: 12),
                    _buildPendingUserCard(
                      name: 'Carlos Eduardo',
                      email: 'carlos.ed@empresa.com',
                      id: '#8821',
                      role: 'Requerente',
                    ),
                    const SizedBox(height: 24),
                  ],

                  // Seção 2: Todos os Usuários
                  if (_selectedFilter != 'Pendentes') ...[
                    _buildSectionHeader('TODOS OS USUÁRIOS'),
                    const SizedBox(height: 12),
                    _buildUserCard(
                      name: 'Marina Costa',
                      email: 'marina.costa@empresa.com',
                      role: 'Admin',
                      status: 'Ativo',
                      accentColor: const Color(0xFFC3F400),
                      roleBgColor: const Color(0x1AC3F400),
                      roleTextColor: const Color(0xFFC3F400),
                      statusColor: const Color(0xFFC3F400),
                      initials: 'MC',
                    ),
                    const SizedBox(height: 12),
                    _buildUserCard(
                      name: 'Ricardo Silva',
                      email: 'tech.ricardo@empresa.com',
                      role: 'Técnico',
                      status: 'Ativo',
                      accentColor: AppColors.primaryButton,
                      roleBgColor: const Color(0x260066FF),
                      roleTextColor: AppColors.brandTitle,
                      statusColor: const Color(0xFFC3F400),
                      initials: 'RS',
                    ),
                    const SizedBox(height: 12),
                    _buildUserCard(
                      name: 'Ana Julia',
                      email: 'ana.julia@empresa.com',
                      role: 'Requerente',
                      status: 'Bloqueado',
                      accentColor: const Color(0xFFFFB4AB),
                      roleBgColor: const Color(0xFF1E2023),
                      roleTextColor: AppColors.textGray,
                      statusColor: const Color(0xFFFFB4AB),
                      initials: 'AJ',
                      isBlocked: true,
                    ),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// TopAppBar customizada com título e subtítulo "Centro de Comando"
  PreferredSizeWidget _buildTopAppBar() {
    return PreferredSize(
      preferredSize: const Size.fromHeight(64.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.85),
          border: const Border(
            bottom: BorderSide(
              color: Color(0x1AFFFFFF),
              width: 1.0,
            ),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A0066FF),
              blurRadius: 15,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                        width: 1.0,
                      ),
                      gradient: const RadialGradient(
                        colors: [
                          Color(0xFF0066FF),
                          Color(0xFF001849),
                        ],
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.auto_awesome,
                        size: 18,
                        color: AppColors.brandTitle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'OnSupport',
                        style: AppTextStyles.brandLogo.copyWith(fontSize: 18),
                      ),
                      const Text(
                        'CENTRO DE COMANDO',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.6,
                          color: Color(0x99B3C5FF),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              IconButton(
                onPressed: () {},
                icon: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  child: const Icon(
                    Icons.settings_outlined,
                    size: 20,
                    color: AppColors.brandTitle,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Campo de busca
  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1.0,
        ),
      ),
      child: TextField(
        controller: _searchController,
        style: AppTextStyles.inputText,
        cursorColor: AppColors.primaryButton,
        decoration: InputDecoration(
          hintText: 'Buscar por nome ou e-mail...',
          hintStyle: AppTextStyles.inputPlaceholder.copyWith(fontSize: 14),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.textGray,
            size: 20,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14.0,
            vertical: 12.0,
          ),
        ),
      ),
    );
  }

  /// Filtros horizontais
  Widget _buildFilterChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _filters.map((filter) {
          final isSelected = _selectedFilter == filter;

          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedFilter = filter;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18.0,
                  vertical: 8.0,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primaryButton.withValues(alpha: 0.2)
                      : Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(10.0),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primaryButton
                        : Colors.white.withValues(alpha: 0.1),
                    width: 1.0,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppColors.primaryButton.withValues(alpha: 0.2),
                            blurRadius: 10,
                          ),
                        ]
                      : [],
                ),
                child: Text(
                  filter,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? AppColors.brandTitle : AppColors.textGray,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  /// Cabeçalho de seção
  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: AppTextStyles.sectionHeader.copyWith(
        fontSize: 11,
        color: AppColors.textGray,
      ),
    );
  }

  /// Card de Usuário Pendente (com ações de Aprovar e Recusar)
  Widget _buildPendingUserCard({
    required String name,
    required String email,
    required String id,
    required String role,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.0),
        child: Stack(
          children: [
            // Faixa lateral esquerda de status (coral)
            Positioned(
              top: 0,
              bottom: 0,
              left: 0,
              width: 4,
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFFFFB59D),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x80FFB59D),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(18.0),
              child: Column(
                children: [
                  // Topo do card: Avatar, Nome, E-mail e Tag Pendente
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(width: 4),
                      // Avatar
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E2023),
                          borderRadius: BorderRadius.circular(14.0),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.1),
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.person_rounded,
                            size: 26,
                            color: AppColors.textGray,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Nome e E-mail
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: AppTextStyles.screenTitle.copyWith(
                                fontSize: 17,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              email,
                              style: AppTextStyles.screenSubtitle,
                            ),
                          ],
                        ),
                      ),

                      // Tag Pendente e ID
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10.0,
                              vertical: 4.0,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0x1AFFB59D),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: const Color(0x33FFB59D),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.circle,
                                  size: 6,
                                  color: Color(0xFFFFB59D),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'PENDENTE',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFFFB59D),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'ID: $id',
                            style: const TextStyle(
                              fontSize: 10,
                              fontFamily: 'monospace',
                              color: Color(0x80C2C6D8),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Divisor sutil
                  Divider(color: Colors.white.withValues(alpha: 0.06), height: 1),
                  const SizedBox(height: 14),

                  // Rodapé do card: Tag de função + Botões Recusar e Aprovar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10.0,
                          vertical: 4.0,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E2023),
                          borderRadius: BorderRadius.circular(6.0),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Text(
                          role,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textWhite,
                          ),
                        ),
                      ),

                      // Botões de Ação
                      Row(
                        children: [
                          // Botão Recusar
                          InkWell(
                            onTap: () {},
                            borderRadius: BorderRadius.circular(8.0),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14.0,
                                vertical: 8.0,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8.0),
                                border: Border.all(
                                  color: const Color(0x4DFFB4AB),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: Color(0xFFFFB4AB),
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Recusar',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFFFB4AB),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),

                          // Botão Aprovar
                          InkWell(
                            onTap: () {},
                            borderRadius: BorderRadius.circular(8.0),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16.0,
                                vertical: 8.0,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryButton,
                                borderRadius: BorderRadius.circular(8.0),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primaryButton
                                        .withValues(alpha: 0.3),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Aprovar',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Card de Usuário Geral (Admin, Técnico, Bloqueado)
  Widget _buildUserCard({
    required String name,
    required String email,
    required String role,
    required String status,
    required Color accentColor,
    required Color roleBgColor,
    required Color roleTextColor,
    required Color statusColor,
    required String initials,
    bool isBlocked = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.0),
        child: Stack(
          children: [
            // Faixa lateral esquerda
            Positioned(
              top: 0,
              bottom: 0,
              left: 0,
              width: 4,
              child: Container(
                decoration: BoxDecoration(
                  color: accentColor,
                  boxShadow: [
                    BoxShadow(
                      color: accentColor.withValues(alpha: 0.5),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 4),
                      // Avatar
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E2023),
                          borderRadius: BorderRadius.circular(12.0),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.1),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            initials,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isBlocked ? AppColors.textGray : Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Informações
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: AppTextStyles.screenTitle.copyWith(
                                fontSize: 16,
                                decoration: isBlocked
                                    ? TextDecoration.lineThrough
                                    : TextDecoration.none,
                                color: isBlocked
                                    ? AppColors.textGray
                                    : AppColors.textWhite,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              email,
                              style: AppTextStyles.screenSubtitle,
                            ),
                          ],
                        ),
                      ),

                      // Menu de Opções
                      IconButton(
                        onPressed: () {},
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          size: 20,
                          color: AppColors.textGray,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(color: Colors.white.withValues(alpha: 0.06), height: 1),
                  const SizedBox(height: 10),

                  // Tags inferiores (Função e Status)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10.0,
                          vertical: 4.0,
                        ),
                        decoration: BoxDecoration(
                          color: roleBgColor,
                          borderRadius: BorderRadius.circular(6.0),
                          border: Border.all(
                            color: roleTextColor.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          role,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: roleTextColor,
                          ),
                        ),
                      ),

                      // Status
                      Row(
                        children: [
                          Icon(
                            Icons.circle,
                            size: 6,
                            color: statusColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            status.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
